#!/bin/sh
# check.sh <before> <after>: what the shell and its commands have to do on every system. The commands find each other by
# PATH, as links to one program do where the system starts images itself: here each is a script that starts the image by
# that name, `<before><name><after>`. What differs is printed, and the end is 1 then.
set -eu
here="$(mktemp -d)"; mkdir "$here/bin" "$here/work"
for name in $($1busybox$2 --list); do
    printf '#!/bin/bash\nexec %s%s%s "$@"\n' "$1" "$name" "$2" > "$here/bin/$name"; chmod +x "$here/bin/$name"
done
cat > "$here/cases.sh" <<'CASES'
bad=0
is() {   # <what> <what it has to print> <commands of the shell>
    got=$(eval "$3" 2>&1) || got="$got [$?]"
    [ "$got" = "$2" ] || { echo "$1: '$got' where '$2' is right"; bad=1; }
}
is arithmetic '42' 'echo $((6 * 7))'
is substitution 'inner outer' 'echo "$(echo inner) outer"'
is pipe 'A B C ' "printf 'b\na\nc\n' | sort | tr 'a-z' 'A-Z' | tr '\n' ' '"
is here 'here 2' 'x=2; cat <<EOT
here $x
EOT'
is subshell '/ 7' '(cd /; pwd; exit 7) | tr "\n" " "; (exit 7); echo $?'
is function '3' 'f() { return 3; }; f; echo $?'
is descriptors 'three' 'exec 3> fd.txt; echo three >&3; exec 3>&-; cat fd.txt'
is pipefail '1' 'set -o pipefail; false | true; echo $?'
is words 'a-b c-' 'printf "a b\nc\n" | while read x y; do echo "$x-$y"; done | tr "\n" " " | sed "s/ \$//"'
is script 'script one' 'printf "#!/bin/sh\necho script \$1\n" > x.sh; chmod +x x.sh; sh ./x.sh one'
is environment '5' 'A=5; export A; sh -c "echo \$A"'
is background 'first second ' '({ sleep 0.1; echo second; } & echo first; wait) | tr "\n" " "'
is wait '3' '(exit 3) & wait $!; echo $?'
is ended '143' 'sleep 9 & sleep 0.3; kill $!; wait $! 2> /dev/null; echo $?'
is trap 'told' 'sh -c "trap \"echo told\" USR1; kill -USR1 \$\$"'
is exit 'left' 'trap "echo left" EXIT; exit 0'
is timeout '143' 'timeout 0.2 sleep 9 2> /dev/null; echo $?'
is in-time '7' 'timeout 9 sh -c "exit 7"; echo $?'
is umask '0022' 'umask 022; umask'
is awk 'HELLO 5' 'echo hello | awk "{ print toupper(\$0), length(\$0) }"'
is sed 'heLLo' 'echo hello | sed s/ll/LL/'
is archive 'z' 'mkdir -p d/e; echo z > d/e/f; tar -cf - d | gzip > d.tgz; rm -r d; tar -xzf d.tgz; cat d/e/f'
is xz 'd/' 'tar -tf d.tgz | head -n 1'
is find 'd/e/f' 'find d -type f | xargs grep -l z'
is names '目录' 'mkdir 目录; ls | grep 目'
is date '1970-01-01' 'date -u -d @0 +%F'
is link 'd/e/f' 'ln -s d/e/f l; readlink l'
is digest '01ba4719c80b6fe911b091a7c05124b64eeece964e09c058ef8f9805daca546b  -' 'echo | sha256sum'
is many '50' 'for i in $(seq 50); do (echo x); done | wc -l'
exit $bad
CASES
cd "$here/work"
timeout 120 env -i PATH="$here/bin" LANG=C.UTF-8 $1sh$2 "$here/cases.sh"
echo "busybox: $(grep -c '^is [a-z]' "$here/cases.sh") cases right"
