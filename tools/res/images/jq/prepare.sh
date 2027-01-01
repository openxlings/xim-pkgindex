#!/bin/sh
# prepare.sh: in jq's source tree: the two files upstream's make writes, by its own rules (Makefile.am).
set -eu
od -v -A n -t o1 -- src/builtin.jq \
    | sed -e 's/$/ /' -e 's/\([0123456789]\) /\1, /g' -e 's/ $//' -e 's/ 0/  0/g' -e 's/ \([123456789]\)/ 0\1/g' > src/builtin.inc
echo '#define JQ_CONFIG "openkal"' > src/config_opts.inc
