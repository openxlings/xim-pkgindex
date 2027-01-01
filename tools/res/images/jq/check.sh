#!/bin/sh
# check.sh <before> <after>: upstream's own tests, by the image: the language, its regular expressions and base64.
set -eu
for suite in jq onig base64; do
    $1jq$2 -L tests/modules --run-tests "tests/$suite.test" > "check.$suite" 2>&1 || { tail -20 "check.$suite"; exit 1; }
    echo "$suite: $(grep 'tests passed' "check.$suite")"
done
