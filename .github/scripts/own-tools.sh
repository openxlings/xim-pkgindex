# Sourced by the package tests.
#
#   own_tools <xlings home> <name>...
#
# A TEST'S OWN TOOLS ARE THE MACHINE'S. The SubOS is on PATH, and the packages installed into it bring programs of these
# names: once a package needs coreutils, every `cut` and `join` of the test was that package's, started by xlings' entry.
# The test then took minutes a package, and compared by the answers of what it tests: `join <(...) <(...)` ended with
# "/dev/fd/63: No such file or directory", which read as no difference. Each name is bound, for this shell and its
# subshells, to the first program of that name on PATH outside the home; the programs under test keep the PATH as it is.
own_tools() {
    local home="$1" tool own
    shift
    for tool in "$@"; do
        while IFS= read -r own; do
            [[ "$own" == "$home"/* ]] || { hash -p "$own" "$tool"; break; }
        done < <(type -aP "$tool")
    done
}
