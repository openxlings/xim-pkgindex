#!/usr/bin/env bash
# Publish a built xim-index artifact + manifest to xlings-res/xim-index on both
# GitHub and GitCode through gitany. Idempotent: creates the release if missing,
# then uploads with clobber. Also refreshes a stable "latest" pointer asset
# (<base>.manifest.json copied to xim-index[-<name>]-latest.json).
#
# Usage:
#   tools/publish_xim_index.sh --version <ver> --dir <artifact-dir> [--name <sub>] \
#       [--github-repo xlings-res/xim-index] [--gitcode-repo xlings-res/xim-index] \
#       [--dry-run] [--skip-github] [--skip-gitcode]
#
# Auth: gitany accounts; gh is only used for the legacy pointer asset, which is
# overwritten by design. GitCode writes need GITCODE_TOKEN in the environment.
set -euo pipefail

VERSION="" DIR="" NAME="" DRY=0 SKIP_GH=0 SKIP_GTC=0
GH_REPO="xlings-res/xim-index" GTC_REPO="xlings-res/xim-index"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --version)     VERSION="$2"; shift 2 ;;
    --dir)         DIR="$2"; shift 2 ;;
    --name)        NAME="$2"; shift 2 ;;
    --github-repo) GH_REPO="$2"; shift 2 ;;
    --gitcode-repo)GTC_REPO="$2"; shift 2 ;;
    --dry-run)     DRY=1; shift ;;
    --skip-github) SKIP_GH=1; shift ;;
    --skip-gitcode)SKIP_GTC=1; shift ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done
[[ -z "$VERSION" || -z "$DIR" ]] && { echo "usage: $0 --version <ver> --dir <artifact-dir> [--name <sub>] [--dry-run]" >&2; exit 2; }

info() { echo "[publish] $*"; }
run()  { if [[ "$DRY" == 1 ]]; then echo "[dry-run] $*"; else "$@"; fi; }

if [[ -z "$NAME" ]]; then BASE="xim-index-${VERSION}"; LATEST="xim-index-latest.json";
else BASE="xim-index-${NAME}-${VERSION}"; LATEST="xim-index-${NAME}-latest.json"; fi

# The client reads the rolling "latest" tag by default (see indexfetch.cppm
# index_tag_()). We also archive each version under v<ver> for reproducibility
# (room for the future X-full/lockfile pinning).
ROLLING_TAG="latest"
ARCHIVE_TAG="v${VERSION}"
ART="$DIR/${BASE}.tar.gz"
MAN="$DIR/${BASE}.manifest.json"
[[ -f "$ART" ]] || { echo "missing artifact: $ART" >&2; exit 1; }
[[ -f "$MAN" ]] || { echo "missing manifest: $MAN" >&2; exit 1; }

# The "latest" pointer is NOT a release asset (gitcode can't overwrite/delete
# those). It is a repo FILE pushed via git (overwriteable) and served raw — see
# tools/push_index_pointers.sh. Here we just emit the pointer JSON into DIR for
# that step to collect.
#
# The artifact tarball IS a release asset, and its name is version-unique --
# but the version is the index COMMIT, so a rerun on an unchanged HEAD (the
# nightly cron) names the file that is already there and --clobber replaces it.
# "Version-unique name" therefore never meant "always a fresh upload". What
# makes the upload safe is that build_xim_index_artifact.sh reuses the already
# published bytes for a version, so a re-upload writes what is already there;
# see the comment there for the 2026-09-05 failure that established it.
LATEST_JSON="$DIR/$LATEST"   # xim-index[-name]-latest.json (collected by pointer push)
cp "$MAN" "$LATEST_JSON"

ensure_release() {  # <platform-host> <repo> <tag>
  local host="$1" repo="$2" tag="$3"
  if [[ "$DRY" == 1 ]]; then
    echo "[dry-run] gitany release create $tag -R $host/$repo"
    return
  fi
  gitany -R "$host/$repo" release create "$tag" -n "$tag" \
    -b "xim package index ($VERSION)" --on-exists skip --target main
}
publish_plan() {  # <platform> <repo> <tag> <file...>
  local platform="$1" repo="$2" tag="$3"; shift 3
  local plan
  plan="$(mktemp)"
  python3 - "$platform" "$repo" "$tag" "$plan" "$@" <<'PY'
import hashlib
import os, json, sys
platform, repo, tag, out, *files = sys.argv[1:]
assets = []
for path in files:
    digest = hashlib.sha256()
    with open(path, "rb") as stream:
        for chunk in iter(lambda: stream.read(1 << 20), b""):
            digest.update(chunk)
    assets.append({"file": os.path.basename(path), "sha256": digest.hexdigest(),
                   "path": path})
org, name = repo.split("/", 1)
plan = [{"platform": platform, "org": org, "repo": name, "tag": tag,
         "assets": assets}]
with open(out, "w", encoding="utf-8") as stream:
    json.dump(plan, stream, indent=2)
with open(out + ".verify", "w", encoding="utf-8") as stream:
    json.dump([{"platform": platform, "org": org, "repo": name, "tag": tag,
                "assets": [{k: v for k, v in asset.items() if k != "path"} for asset in assets]}],
              stream, indent=2)
PY
  if [[ "$DRY" == 1 ]]; then
    echo "[dry-run] gitany mirror --plan $plan"; cat "$plan"
    rm -f "$plan"; return
  fi
  if gitany mirror --plan "$plan" --parallel 2; then
    :
  else
    rc=$?
    if [[ "$rc" -ne 6 ]]; then
      rm -f "$plan" "$plan.verify"
      return "$rc"
    fi
    # GitHub may serve a freshly uploaded asset with a stale CDN object. The
    # upload is done; retry the verification-only plan before failing.
    for _ in 1 2 3 4 5; do
      sleep 5
      if gitany mirror --plan "$plan.verify" --parallel 2; then
        rc=0
        break
      fi
    done
    [[ "$rc" -eq 0 ]] || { rm -f "$plan" "$plan.verify"; return "$rc"; }
  fi
  rm -f "$plan" "$plan.verify"
}
publish_gh_asset() {  # <tag> <file>
  local tag="$1" file="$2"
  if [[ "$DRY" == 1 ]]; then
    echo "[dry-run] gh release upload $tag $file -R $GH_REPO --clobber"
    return
  fi
  gh release upload "$tag" "$file" -R "$GH_REPO" --clobber
}
publish_gitcode() {  # <tag> <file...>
  local tag="$1"; shift
  ensure_release gitcode.com "$GTC_REPO" "$tag"
  publish_plan gitcode "$GTC_REPO" "$tag" "$@"
}

if [[ "$SKIP_GH" == 0 ]]; then
  info "GitHub $GH_REPO: artifact -> rolling '$ROLLING_TAG' + archive '$ARCHIVE_TAG'"
  # Artifact (version-unique -> fresh) + the legacy release-asset .json pointer
  # for backward compat: pre-0.4.54 clients read xim-index[-sub]-latest.json from
  # the release (gh --clobber can overwrite it). 0.4.54+ clients read the combined
  # repo-file pointer (tools/push_index_pointers.sh). GitCode can't overwrite a
  # release asset, so the legacy pointer is github-only; old CN clients fall to it.
  # The archive first: a version's copy there is what lets the rolling release
  # forget it. Then the rolling one, trimmed to this index's newest versions --
  # a release holds at most 1000 assets, and a full one refuses every upload.
  ensure_release github.com "$GH_REPO" "$ARCHIVE_TAG"
  publish_plan github "$GH_REPO" "$ARCHIVE_TAG" "$ART" "$MAN"
  if [[ "$DRY" == 1 ]]; then
    echo "[dry-run] python3 tools/xim_index_rolling.py --repo $GH_REPO trim --base '$NAME' --keep ${XIM_INDEX_ROLLING_KEEP:-50}"
  else
    python3 "$(dirname "${BASH_SOURCE[0]}")/xim_index_rolling.py" --repo "$GH_REPO" --tag "$ROLLING_TAG" \
      trim --base "$NAME" --keep "${XIM_INDEX_ROLLING_KEEP:-50}"
  fi
  ensure_release github.com "$GH_REPO" "$ROLLING_TAG"
  # gitany's asset listing stops at 30 entries. The rolling release carries
  # hundreds, so a version whose name falls outside that window looks absent:
  # a rerun then tries to upload it again and gets 422. gh addresses the release
  # directly, and --clobber is safe because the build reuses published bytes.
  publish_gh_asset "$ROLLING_TAG" "$ART"
  publish_gh_asset "$ROLLING_TAG" "$LATEST_JSON"
fi
if [[ "$SKIP_GTC" == 0 ]]; then
  info "GitCode $GTC_REPO: artifact -> rolling '$ROLLING_TAG' + archive '$ARCHIVE_TAG'"
  publish_gitcode "$ROLLING_TAG" "$ART"
  publish_gitcode "$ARCHIVE_TAG" "$ART"
fi
echo "[publish] pointer JSON emitted: $LATEST_JSON (push via tools/push_index_pointers.sh)"

DESTS=""
[[ "$SKIP_GH"  == 0 ]] && DESTS="$GH_REPO(gh)"
[[ "$SKIP_GTC" == 0 ]] && DESTS="${DESTS:+$DESTS, }$GTC_REPO(gitany)"
info "Published $BASE (+ $LATEST pointer; tags: $ROLLING_TAG, $ARCHIVE_TAG) to: ${DESTS:-<none>}"
