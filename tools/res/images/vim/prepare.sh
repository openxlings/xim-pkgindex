#!/bin/sh
# prepare.sh: in vim's source tree, with the files of this directory in it: upstream's configuration for the words
# below, less what an image has not (openkal_config.h), the units its Makefile compiles, and `payload`, the runtime
# files beside the program.
set -eu
# No window system, no library loaded by name, and no terminal inside the editor, which takes a pseudo-terminal.
./configure -q --prefix=/usr --with-features=huge --disable-gui --without-x --without-wayland --disable-nls --enable-multibyte \
    --disable-netbeans --disable-canberra --disable-libsodium --disable-gpm --disable-sysmouse --disable-selinux --disable-smack \
    --disable-xsmp --disable-acl --disable-xattr --disable-terminal --with-tlib=ncursesw > /dev/null
echo '#include "../../openkal_config.h"' >> src/auto/config.h
echo '/* the headers of the C library and of ncurses declare what is used */' > src/auto/osdef.h
cp openkal_pathdef.c src/pathdef.c
printf 'include Makefile\nprint-%%: ; @echo $($*)\n' > src/print.mk
make -s -C src -f print.mk print-OBJ | tr ' ' '\n' | sed -n 's|^objects/\(.*\)\.o$|\1.c|p' | grep -vx main.c | sort | while read -r unit; do
    if [ -f "src/$unit" ]; then echo "    \"src/$unit\","; else echo "    \"src/xdiff/$unit\","; fi
done > units.toml
sed -i -e '/@SOURCES@/{r units.toml' -e 'd}' mcpp.toml
mkdir -p payload/share/vim
version="$(sed -n 's/^#define VIM_VERSION_\(MAJOR\|MINOR\)[[:space:]]*\([0-9]*\).*/\2/p' src/version.h | tr -d '\n')"
cp -R runtime "payload/share/vim/vim$version"
rm -rf "payload/share/vim/vim$version/"*/testdir   # upstream's own tests of them
cp LICENSE payload/
