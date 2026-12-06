#!/usr/bin/env bash
# Publish the graphics-stack payloads to xlings-res, both regions.
#
# Chain per mcpp's docs/10-publishing-a-library.md, applied to xim-pkgindex:
#
#   tarball → github.com/xlings-res/<name> release  (GLOBAL)
#           → gitcode.com/xlings-res/<name>         (CN, byte-identical)
#           → recipe in this repo pointing at both, with the sha256
#
# Verification is not optional and not a HEAD request. GitCode answers HEAD
# with 401 and GET with a redirect to its CDN, so an asset checked with HEAD
# reads as broken while an asset checked only for existence can still be the
# wrong bytes. Both regions are downloaded and compared against the local file.
#
# Usage:  publish.sh <distdir> [name-version ...]      (default: everything)
#
# Any `<name>-<version>-linux-<arch>.tar.gz` is accepted, so the repack tool's
# output (.agents/tools/repack/) goes through the same chain; a `.sha256`
# sidecar next to a tarball is published with it. XLINGS_RES_NOTES overrides
# the release notes, which otherwise describe a subos build.
set -uo pipefail

DIST="${1:?usage: publish.sh <distdir> [pkg ...]}"; shift || true
ORG=xlings-res
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

log()  { echo "[publish] $*"; }
warn() { echo "[publish] WARN: $*" >&2; }
fail() { echo "[publish] FAIL: $*" >&2; exit 1; }

command -v gh  >/dev/null || fail "gh not found"
HAVE_GITANY=1
command -v gitany >/dev/null || { HAVE_GITANY=0; warn "gitany not found — CN mirror will be skipped"; }

shopt -s nullglob
FILES=("$DIST"/*.tar.gz)
[[ ${#FILES[@]} -gt 0 ]] || fail "no tarballs in $DIST"

README_DIR="${XLINGS_GFX_README_DIR:-/tmp/xlings-res-readme}"

MANIFEST="$DIST/RECIPE-DATA.txt"
: > "$MANIFEST"
BADGLOBAL=0
BADCN=()
# GitCode answers 401 (not 429) to the upload after a few in a row, and the
# same token works again minutes later: the CN half is tried until it reads
# back, with a pause between tries, and a package whose CN copy never did
# fails the run (exit 3) by name.
CN_TRIES="${XLINGS_RES_CN_TRIES:-5}"
CN_PAUSE="${XLINGS_RES_CN_PAUSE:-60}"

for f in "${FILES[@]}"; do
    base="$(basename "$f")"                       # name-version-linux-<arch>.tar.gz
    stem="${base%.tar.gz}"; stem="${stem%-linux-*}"
    # A rebuild under an unchanged version key is `name-version-r<N>`
    # (build-glibc.sh; `revision` in docs/V2/xpackage-spec.md), and its
    # release tag is `version-r<N>`. Splitting at the last `-` alone would
    # publish it as package `name-version`, tag `r<N>`.
    if [[ "$stem" =~ ^(.+)-([^-]+-r[0-9]+)$ ]]; then
        name="${BASH_REMATCH[1]}"
        version="${BASH_REMATCH[2]}"
    else
        name="${stem%-*}"
        version="${stem##*-}"
    fi
    [[ -n "$name" && -n "$version" ]] || { warn "cannot parse $base"; continue; }

    if [[ $# -gt 0 ]] && ! printf '%s\n' "$@" | grep -qx "$stem"; then continue; fi

    sha="$(sha256sum "$f" | cut -d' ' -f1)"
    log "$name $version  ($(du -h "$f" | cut -f1))"

    gh repo view "$ORG/$name" >/dev/null 2>&1 || {
        gh repo create "$ORG/$name" --public \
           --description "xlings-res payload: $name" >/dev/null 2>&1 \
          || warn "could not create $ORG/$name (may already exist)"
    }

    # The README is the repo's first commit, and that is load-bearing rather
    # than tidy: GitHub refuses to create a release on an empty repository
    # ("HTTP 422: Repository is empty"), so a freshly created payload repo
    # cannot receive its asset until something is committed. It also carries
    # the build details — a payload repo holds only tarballs, so how those
    # bytes were produced exists nowhere else.
    if [[ -f "$README_DIR/$name/README.md" ]]; then
        b64="$(base64 -w0 "$README_DIR/$name/README.md")"
        cur_sha="$(gh api "repos/$ORG/$name/contents/README.md" -q .sha 2>/dev/null || true)"
        if [[ -n "$cur_sha" ]]; then
            gh api "repos/$ORG/$name/contents/README.md" -X PUT \
               -f message="docs: how this payload is built" \
               -f content="$b64" -f sha="$cur_sha" >/dev/null 2>&1 \
              || warn "$name: README update failed"
        else
            gh api "repos/$ORG/$name/contents/README.md" -X PUT \
               -f message="docs: how this payload is built" \
               -f content="$b64" >/dev/null 2>&1 \
              || warn "$name: README create failed"
        fi
    fi

    # Errors are shown, not swallowed. The first version of this script sent
    # every gh invocation to /dev/null, so all twenty-two packages failed
    # identically and silently on "Repository is empty" — a diagnosis the
    # output could not support.
    if ! gh release view "$version" --repo "$ORG/$name" >/dev/null 2>&1; then
        gh release create "$version" --repo "$ORG/$name" \
             --title "$version" --notes "${XLINGS_RES_NOTES:-Built from source against the xlings subos glibc.}" \
          || { warn "$name: cannot create release $version"; continue; }
    fi
    assets=("$f"); [[ -f "$f.sha256" ]] && assets+=("$f.sha256")
    gh release upload "$version" "${assets[@]}" --repo "$ORG/$name" --clobber \
      || { warn "$name: GitHub upload failed"; continue; }

    GLOBAL="https://github.com/$ORG/$name/releases/download/$version/$base"
    CN="https://gitcode.com/$ORG/$name/releases/download/$version/$base"

    # Verify by downloading, from both regions, and comparing bytes. A mirror
    # that 200s with different content is the failure this catches; a digest
    # in the recipe would then be right for one region and wrong for the other.
    ok_global=no ok_cn=no
    if curl -fsSL --retry 2 --max-time 300 -o "$TMP/g.bin" "$GLOBAL" 2>/dev/null \
       && cmp -s "$TMP/g.bin" "$f"; then ok_global=yes; fi

    if [[ $HAVE_GITANY -eq 1 ]]; then
        python3 "$ROOT/tools/xpkg_ci.py" --workspace "$ROOT" ensure-repo "$name" >/dev/null 2>&1 \
          || warn "$name: could not provision the GitCode repo"
        for try in $(seq 1 "$CN_TRIES"); do
            gitany -R "gitcode.com/$ORG/$name" release create "$version" -n "$version" \
              -b "${XLINGS_RES_NOTES:-Built from source against the xlings subos glibc.}" \
              --on-exists skip --target main >/dev/null 2>&1 \
              || warn "$name: could not create the GitCode release (try $try)"
            gitany asset upload "$f" -T "$version" -R "gitcode.com/$ORG/$name" >/dev/null 2>&1 \
              || warn "$name: GitCode asset upload reported a problem (try $try)"
            if [[ -f "$f.sha256" ]]; then
                gitany asset upload "$f.sha256" -T "$version" -R "gitcode.com/$ORG/$name" >/dev/null 2>&1 \
                  || warn "$name: GitCode sidecar upload reported a problem (try $try)"
            fi
            if curl -fsSL --retry 2 --max-time 300 -o "$TMP/c.bin" "$CN" 2>/dev/null \
               && cmp -s "$TMP/c.bin" "$f"; then ok_cn=yes; break; fi
            [[ $try -lt $CN_TRIES ]] && { log "  CN not read back yet; again in ${CN_PAUSE}s"; sleep "$CN_PAUSE"; }
        done
        [[ "$ok_cn" == yes ]] || BADCN+=("$name $version")
    fi

    log "  GLOBAL=$ok_global  CN=$ok_cn  sha256=${sha:0:16}…"
    [[ "$ok_global" == yes ]] || { warn "$name: GLOBAL asset does not match the local file"; BADGLOBAL=$((BADGLOBAL+1)); }

    printf '%s|%s|%s|%s|%s|%s\n' "$name" "$version" "$sha" "$GLOBAL" "$CN" "$ok_cn" >> "$MANIFEST"
done

log "recipe data → $MANIFEST"

# Every failure above was a `warn` and a `continue`, and the script then ended
# on a success line. So a run where GitHub refused all twenty-two releases and
# one where all twenty-two verified byte-for-byte both exited 0 — and the exit
# code is the only part a caller reads.
#
# 1 if a GLOBAL asset does not match what we uploaded; 3 if the CN half was
# never attempted or did not read back (a publish that reached one region of
# two is not a publish: after xim-pkgindex #1477 the whole aarch64 graphics
# closure was on GitHub and answered 404 on GitCode, and the run had exited 0).
if [[ "$BADGLOBAL" -gt 0 ]]; then
    fail "$BADGLOBAL package(s): the GLOBAL asset does not match the local file"
fi
if [[ $HAVE_GITANY -eq 0 ]]; then
    echo "[publish] NOT DONE: no gitany, so the CN mirror was not published or verified" >&2
    exit 3
fi
if [[ ${#BADCN[@]} -gt 0 ]]; then
    echo "[publish] NOT DONE: the CN copy of ${#BADCN[@]} package(s) did not read back after $CN_TRIES tries:" >&2
    printf '[publish]   %s\n' "${BADCN[@]}" >&2
    echo "[publish] run publish.sh again for them (an asset GitCode already has is not uploaded twice)" >&2
    exit 3
fi
