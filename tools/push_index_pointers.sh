#!/usr/bin/env bash
# Assemble the COMBINED index pointer (xim-index-pointers.json) from the per-index
# manifests in <dir> and push it into xlings-res/xim-index on GitHub and GitCode
# as a REPO FILE (served raw: raw.githubusercontent.com/.../main/<f> and
# raw.gitcode.com/.../raw/main/<f>), updated by git push.
#
# Why one combined file (not per-index): the client then needs ONE raw fetch for
# all indexes (main + subs), avoiding gitcode raw rate-limiting. Why a repo file
# (not a release asset): gitcode release assets can't be overwritten or
# deleted (API 405); a repo file IS overwriteable via git push. Artifacts stay
# release assets (version-unique names, create-only).
#
# Usage: tools/push_index_pointers.sh <dir-with-*-latest.json>
# Auth:  XLINGS_RES_TOKEN (github), GITCODE_TOKEN (gitcode)
# Repos: GH_REPO_SLUG / GTC_REPO_SLUG (default xlings-res/xim-index)
set -euo pipefail

DIR="${1:?usage: push_index_pointers.sh <dir>}"
GH_REPO_SLUG="${GH_REPO_SLUG:-xlings-res/xim-index}"
GTC_REPO_SLUG="${GTC_REPO_SLUG:-xlings-res/xim-index}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# #476: the newest xlings release, recorded at the pointer top level. A
# client routed to an older snapshot reads that snapshot's own xlings recipe,
# which names the `latest` of its era -- without this it could never learn a
# newer client exists, and could never leave the snapshot it was routed to.
CLIENT_LATEST_ARGS=""
if [[ -n "${XLINGS_CLIENT_LATEST:-}" ]]; then
  CLIENT_LATEST_ARGS="--client-latest=xlings=${XLINGS_CLIENT_LATEST}"
fi


compgen -G "$DIR/*-latest.json" >/dev/null 2>&1 || { echo "[pointers] no *-latest.json in $DIR" >&2; exit 1; }

# Assemble combined pointer: filename xim-index-latest.json -> key "xim";
# xim-index-<name>-latest.json -> key "<name>".
COMBINED="$DIR/xim-index-pointers.json"
python3 - "$DIR" "$COMBINED" <<'PY'
import sys, json, glob, os, re
d, out = sys.argv[1], sys.argv[2]
indexes = {}
for f in sorted(glob.glob(os.path.join(d, "*-latest.json"))):
    name = os.path.basename(f)
    if name == "xim-index-pointers.json": continue
    m = re.match(r'xim-index-(?:(.+)-)?latest\.json$', name)
    if not m: continue
    key = m.group(1) or "xim"
    try: indexes[key] = json.load(open(f, encoding="utf-8"))
    except Exception as e: print(f"[pointers] skip {name}: {e}", file=sys.stderr)
json.dump({"format_version": 2, "indexes": indexes}, open(out, "w", encoding="utf-8"), indent=2)
print(f"[pointers] combined {len(indexes)} index(es): {', '.join(sorted(indexes))}")
PY

push_one() {  # <host> <repo-slug> <username> <password> <label>
  local host="$1" slug="$2" user="$3" password="$4" label="$5"
  local tmp repo askpass
  tmp="$(mktemp -d)"
  repo="$tmp/repo"
  askpass="$tmp/askpass"
  # The token never enters a URL, an argument or the askpass file. git reads
  # the username/password from the environment through this helper.
  cat >"$askpass" <<'SH'
#!/bin/sh
case "$1" in
  *Username*) printf '%s\n' "${GIT_ASKPASS_USERNAME:-}" ;;
  *Password*) printf '%s\n' "${GIT_ASKPASS_PASSWORD:-}" ;;
esac
SH
  chmod 700 "$askpass"
  export GIT_ASKPASS="$askpass" GIT_TERMINAL_PROMPT=0
  export GIT_ASKPASS_USERNAME="$user" GIT_ASKPASS_PASSWORD="$password"
  if ! git clone -q --depth 1 "https://${host}/${slug}.git" "$repo" 2>/dev/null; then
    echo "[pointers] $label: clone failed (skip)"
    unset GIT_ASKPASS GIT_TERMINAL_PROMPT GIT_ASKPASS_USERNAME GIT_ASKPASS_PASSWORD
    rm -rf "$tmp"
    return 0
  fi
  # Clean legacy per-index pointers + any probe files; keep only the combined one.
  rm -f "$repo"/xim-index-*latest.json "$repo"/ptest.* "$repo"/ptestnoext "$repo"/pov.json 2>/dev/null || true
  # MERGE our (re)built keys INTO the existing combined pointer, preserving
  # sibling indexes' keys. Each index repo (xim, awesome, scode, d2x) publishes
  # independently and must update ONLY its own key — a plain overwrite would drop
  # the others (regression seen when xim-pkgindex's per-repo CI published alone).
  # #476: the merge also carries an addressable history per index and the
  # newest client version. Extracted to a script so the retention policy is
  # testable -- "which snapshots stay reachable" is the whole feature.
  python3 "$SCRIPT_DIR/merge_index_pointer.py" \
      "$repo/xim-index-pointers.json" "$COMBINED" $CLIENT_LATEST_ARGS
  git -C "$repo" add -A
  if git -C "$repo" diff --cached --quiet; then
    echo "[pointers] $label: no change"
    unset GIT_ASKPASS GIT_TERMINAL_PROMPT GIT_ASKPASS_USERNAME GIT_ASKPASS_PASSWORD
    rm -rf "$tmp"
    return 0
  fi
  git -C "$repo" -c user.email=ci@xlings.dev -c user.name=xlings-ci \
      commit -qm "chore: update combined index pointer"
  if git -C "$repo" push -q origin HEAD:main 2>/dev/null; then
    echo "[pointers] $label: pushed"
  else
    echo "[pointers] $label: push failed (non-blocking)"
  fi
  unset GIT_ASKPASS GIT_TERMINAL_PROMPT GIT_ASKPASS_USERNAME GIT_ASKPASS_PASSWORD
  rm -rf "$tmp"
}

if [[ -n "${XLINGS_RES_TOKEN:-}" ]]; then
  push_one "github.com" "$GH_REPO_SLUG" "x-access-token" "$XLINGS_RES_TOKEN" "github"
else
  echo "[pointers] XLINGS_RES_TOKEN unset; skipping github"
fi
if [[ -n "${GITCODE_TOKEN:-}" && "${INDEX_GITCODE_ENABLED:-true}" == "true" ]]; then
  push_one "gitcode.com" "$GTC_REPO_SLUG" "oauth2" "$GITCODE_TOKEN" "gitcode"
else
  echo "[pointers] GITCODE_TOKEN unset; skipping gitcode"
fi
