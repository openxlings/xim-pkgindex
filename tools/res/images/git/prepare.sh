#!/bin/sh
# prepare.sh: in git's source tree: the headers its Makefile generates, the units it compiles for these words, which
# openkal_config.h states to the compiler, and `payload`, what lies beside the program: the templates, and the shell
# scripts `git submodule` is. No name of git's own is there: a script's shell finds `git` in PATH, where the package's
# command is a program every system starts.
set -eu
words="uname_S=openkal prefix=/ gitexecdir=libexec/git-core template_dir=share/git-core/templates sysconfdir=/etc SHELL_PATH=/bin/sh
    NO_OPENSSL=1 NO_GETTEXT=1 NO_EXPAT=1 NO_TCLTK=1 NO_PERL=1 NO_PYTHON=1 NO_RUST=1 NO_REGEX=NeedsStartEnd NO_POSIX_GOODIES=1
    RUNTIME_PREFIX=1 HAVE_GETDELIM=1 HAVE_PATHS_H=1 HAVE_CLOCK_GETTIME=1 HAVE_CLOCK_MONOTONIC=1 HAVE_DEV_TTY=1 CSPRNG_METHOD=getentropy"
make -s $words GIT-VERSION-FILE version-def.h config-list.h command-list.h hook-list.h git-submodule git-sh-setup git-sh-i18n
printf 'include Makefile\nprint-%%: ; @echo $($*)\n' > print.mk
make -s -f print.mk $words print-LIB_OBJS print-BUILTIN_OBJS print-XDIFF_OBJS print-REFTABLE_OBJS | tr ' ' '\n' | grep '\.o$' > units
{ cat units; printf '%s\n' http.o http-walker.o openkal_git.o openkal_remote.o openkal_envsubst.o; } | sort -u | sed 's/\(.*\)o$/    "\1c",/' > units.toml
sed -i -e '/@SOURCES@/{r units.toml' -e 'd}' mcpp.toml
make -s -C templates > /dev/null
mkdir -p payload/libexec/git-core payload/share/git-core
cp git-submodule git-sh-setup git-sh-i18n payload/libexec/git-core/
cp -R templates/blt payload/share/git-core/templates
cp COPYING payload/LICENSE
