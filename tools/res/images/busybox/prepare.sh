#!/bin/sh
# prepare.sh: in busybox's source tree, with the files of this directory in it: the configuration of the image, the
# headers upstream's build generates, and the units it compiles, which mcpp.toml names.
#
# applets.txt says what the image holds: the shell and the commands that work on files, text, archives and processes.
# What asks Linux's kernel for something openkal has no word for (mounts, modules, interfaces, init, accounts) is left
# out. Each applet has the features upstream's default gives it, with these exceptions:
#   - set-user-ID: an image gains no right;
#   - the hash units written in assembler for x86: one image's commands are the other's;
#   - every character a UTF-8 terminal can show is one to show, as in the package's Linux form.
set -eu
make -s defconfig > /dev/null 2>&1
want=" $(tr '\n ' '  ' < applets.txt | tr 'a-z' 'A-Z') "
grep -rhoE '//applet:IF_[A-Z0-9_]+\(' --include='*.c' . | sed 's/.*IF_//; s/(//' | sort -u > applets.all
while read -r name; do
    case "$want" in *" $name "*) ;; *) sed -i "s/^CONFIG_$name=y\$/# CONFIG_$name is not set/" .config ;; esac
done < applets.all
for name in $(tr 'a-z' 'A-Z' < applets.txt); do
    grep -q "^CONFIG_$name=y\$" .config || { echo "prepare.sh: busybox has no applet $name" >&2; exit 1; }
done
off() { sed -i "s/^CONFIG_$1=y\$/# CONFIG_$1 is not set/" .config; }
on() { sed -i "s/^# CONFIG_$1 is not set\$/CONFIG_$1=y/" .config; }
off FEATURE_SUID; off SHA1_HWACCEL; off SHA256_HWACCEL
on UNICODE_WIDE_WCHARS; on UNICODE_COMBINING_WCHARS
sed -i 's/^CONFIG_LAST_SUPPORTED_WCHAR=.*/CONFIG_LAST_SUPPORTED_WCHAR=0/' .config
yes '' | make oldconfig > /dev/null 2>&1 || true
# `jobs` and the shell's own `kill` come with job control, and its groups at a terminal are not there: no word about it.
sed -i "/can't access tty; job control turned off/d" shell/ash.c

# Built once for this machine: Kbuild then has generated its headers, and its objects are the units of the image.
make -j"$(nproc)" busybox > build.log 2>&1 || { tail -30 build.log >&2; exit 1; }
mkdir -p payload/share/busybox
./busybox --list > payload/share/busybox/applets   # the names the package's install() makes beside the program
cp LICENSE payload/
find applets archival console-tools coreutils debianutils editors findutils libbb libpwdgrp miscutils networking \
    procps shell util-linux -name '*.o' ! -name 'built-in.o' | sed 's/o$/c/' | sort > units
: > units.toml
sed -i 's|^coreutils/timeout.c$|openkal_timeout.c|' units   # an image ends its own children alone
while read -r unit; do [ ! -f "$unit" ] || [ "$unit" = applets/applets.c ] || echo "    \"$unit\"," >> units.toml; done < units
sed -i -e '/@SOURCES@/{r units.toml' -e 'd}' mcpp.toml
