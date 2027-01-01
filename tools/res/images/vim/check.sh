#!/bin/sh
# check.sh <before> <after>: what vim has to do on every system: find its runtime files, edit in a script, call the
# system's shell, and start at a terminal whose description the machine may not have.
set -eu
here="$(mktemp -d)"
printf '#!/bin/sh\nexec %svim%s "$@"\n' "$1" "$2" > "$here/vim"; chmod +x "$here/vim"
VIM="$PWD/payload/share/vim"; export VIM
cd "$here"
printf 'b\na\nc\n' > t.c
./vim -es -N -u NONE -c 'if !filereadable($VIMRUNTIME . "/syntax/c.vim") | cquit | endif' -c '%sort' -c '%s/a/A/' \
    -c 'call append("$", trim(system("echo from-the-shell")))' -c 'wq' t.c
[ "$(tr '\n' ' ' < t.c)" = "A b c from-the-shell " ] || { echo "vim: the file is '$(cat t.c)'"; exit 1; }
TERM=xterm-256color TERMINFO="$here/none" script -qec "./vim -N -u NONE -c 'syntax on' -c 'call writefile([&term, synIDattr(synID(1, 1, 1), \"name\")], \"seen\")' -c 'q!' x.c" /dev/null > /dev/null
grep -qx xterm-256color seen || { echo "vim: no terminal: $(cat seen)"; exit 1; }
echo "vim: its runtime, a script, the shell and a terminal"
