#!/usr/bin/env bash
# The extension indexes beside the main index on Gitee, from which a client whose mirror is CN clones them:
#   tools/mirror_sub_indexes.sh [name...]      # default: awesome scode d2x
# Each branch main is what its repository on GitHub has; nothing is kept that is not there. It pushes over SSH with the
# key GIT_SSH_COMMAND names (gitee-sync.yml), and reads back what it pushed.
set -euo pipefail
declare -A from=(
    [awesome]=https://github.com/openxlings/xim-pkgindex-awesome.git
    [scode]=https://github.com/openxlings/xim-pkgindex-scode.git
    [d2x]=https://github.com/d2learn/xim-pkgindex-d2x.git
)
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
[ $# -gt 0 ] || set -- awesome scode d2x
for name in "$@"; do
    url="${from[$name]:?$name is no extension index}"
    to="git@gitee.com:Sunrisepeak/xim-pkgindex-$name.git"
    git clone -q --bare --single-branch --branch main "$url" "$work/$name"
    git -C "$work/$name" push -q --force "$to" main:main
    here="$(git -C "$work/$name" rev-parse main)" there="$(git ls-remote "$to" refs/heads/main | cut -f1)"
    [ "$here" = "$there" ] || { echo "::error::$to has $there, and $url has $here"; exit 1; }
    echo "$name: $here"
done
