#!/bin/sh
# check.sh <before> <after>: what git has to do on every system, in an empty home: a repository's work, a clone of this
# machine with a submodule, and one over https.
set -eu
here="$(mktemp -d)"; mkdir "$here/home" "$here/bin"
for name in git git-upload-pack git-receive-pack git-upload-archive; do
    printf '#!/bin/sh\nexec %s%s%s "$@"\n' "$1" "$name" "$2" > "$here/bin/$name"; chmod +x "$here/bin/$name"
done
cat > "$here/cases.sh" <<'CASES'
set -eu
git config --global user.name check; git config --global user.email check@example.org
git config --global init.defaultBranch main; git config --global protocol.file.allow always
git init -q part; echo one > part/a; git -C part add a; git -C part commit -qm one
git init -q whole; cd whole; echo first > f; git add f; git commit -qm first
git checkout -qb side; echo side > s; git add s; git commit -qm side
git checkout -q main; echo second >> f; git commit -qam second; git merge -q -m merged side
git submodule --quiet add "$HOME/part" part; git commit -qm submodule
git gc -q; git fsck --strict; cd ..
git clone -q --recursive whole copy
[ "$(cat copy/part/a)" = one ]; [ "$(git -C copy log --format=%s | tr '\n' ' ')" = "submodule merged second side first " ]
git -C copy archive HEAD f | tar -tf - | grep -qx f
echo third > copy/f; git -C copy commit -qam third; git -C copy push -q origin main:pushed
git -C whole log -1 --format=%s pushed | grep -qx third
git clone -q --depth 1 https://github.com/openxlings/xim-pkgindex-template.git remote; [ -d remote/.git ]
CASES
cd "$here/home"
timeout 300 env -i HOME="$here/home" PATH="$here/bin:/usr/bin:/bin" ${https_proxy:+https_proxy=$https_proxy} GIT_CONFIG_NOSYSTEM=1 \
    GIT_SSL_CAINFO=/etc/ssl/certs/ca-certificates.crt sh "$here/cases.sh"
echo "git: a repository, a clone with a submodule, a push and a clone over https"
