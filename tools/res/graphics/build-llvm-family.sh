#!/usr/bin/env bash
# Build one LLVM release as the index's shared-library family: `llvm-dev`, the
# development kit, and `libllvm`, the runtime library, from ONE build.
#
#   build-llvm-family.sh <version>          e.g. 22.1.8, 23.1.3
#
# Design: .agents/docs/llvm-dev.md ("The LLVM line").
#
# WHAT IT MAKES
#
#   $WORK/dist/llvm-dev-<v>-linux-<arch>.tar.gz   (top directory llvm-dev-<v>)
#       bin/ include/ lib/ share/: a complete install of LLVM and Clang with
#       the shared libLLVM.so and libclang-cpp.so, llvm-config, lib/cmake/llvm
#       and lib/cmake/clang, X86, AMDGPU and SPIRV. The kit consumers build
#       against: `find_package(LLVM)`, `find_package(Clang)`, `llvm-config`.
#   $WORK/dist/libllvm-<v>-linux-<arch>.tar.gz    (top directory libllvm-<v>)
#       lib/libLLVM.so.* alone: the run-time half, byte-identical to the
#       library inside the kit. The caller publishes it as xim:libllvm of the
#       same version; the kit and the library of one version are one build.
#
# ARCHITECTURES: linux x86_64 and aarch64, each built natively in a SubOS of
# that architecture (the resource factory runs on ubuntu-24.04 and
# ubuntu-24.04-arm). The configuration, targets and checks are the same; the
# measured symbol floors come from the payload built.
#
# WHY ONE BUILD, AND WHY SHARED
#
# The two halves of an LLVM are ABI-locked to their major.minor (libLLVM's
# SONAME is libLLVM.so.<major>.<minor>, its symbols carry @LLVM_<major>.<minor>).
# A kit built in one place and a library built in another is a pair nobody has
# checked. And a kit of static archives cannot be linked next to a process that
# loads libLLVM.so (two copies of LLVM's command-line registry in one process),
# which is what mesa's `-Dshared-llvm=enabled` does. So the index has one
# flavour of LLVM for programs that link it: the shared one, as build-libllvm.sh
# already makes for mesa.
#
# What the toolchain `llvm` package carries is a different thing (a carve of
# upstream's release: statically linked tools, no headers, no libLLVM). This
# script is not a way around it and `llvm` is not a source for it.
#
# build-llvm-dev.sh is the OTHER llvm-dev: the 20.1.x bundle that adds
# SPIRV-LLVM-Translator and libclc for mesa's build. It stays as it is; mesa's
# pin (libllvm 20.1.7) does not move.
#
# TARGETS: X86;AMDGPU;SPIRV, as build-llvm-dev.sh's 20.1.7.1. SPIRV is an
# official target of 22 and 23 (it was experimental in 20).
#
# COMPILER: gcc 15.x on x86_64 (16.1.0 ICEs on AMDGPUAsmParser.cpp, and 15.1.0
# is the version whose runtime gcc-runtime ships, so the C++ ABI of the payload
# is the runtime's by construction). aarch64 has no gcc 15 in the index: the
# build uses gcc 16.2.0 there, the same compiler as libllvm 20.1.7's aarch64
# payload; res-build checks the payload needs no symbol version beyond
# gcc-runtime 15.1.0.
#
# THE BUILD MACHINE STAYS OUT. The tools are linked with an $ORIGIN rpath
# (CMAKE_BUILD_WITH_INSTALL_RPATH), so nothing needs the build home to run; what
# is left is text: llvm-config embeds the source and build directories, and the
# PT_INTERP of a program names the loader of the home that linked it.
# neutralize-build-paths.py rewrites the first, scrub-builder-paths.py the
# second and then fails the build if any file still names the machine.
#
# Exit codes follow .agents/tools/README.md:
#   0 built and packaged · 1 the build broke · 3 it never started
set -uo pipefail

VERSION="${1:?usage: build-llvm-family.sh <version>}"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] \
    || { echo "[llvm-family] FAIL: '$VERSION' is not an upstream release (<major>.<minor>.<patch>); a rebuild is a -r<N> of the asset, not of the source" >&2; exit 1; }
MAJOR="${VERSION%%.*}"
SERIES="${VERSION%.*}"                     # 22.1: libLLVM's SONAME

SUBOS_NAME="${XLINGS_GFX_SUBOS:-gfxbuild}"
XHOME="${XLINGS_HOME:-$HOME/.xlings}"
SUBOS="$XHOME/subos/$SUBOS_NAME"
WORK="${XLINGS_GFX_WORK:-${TMPDIR:-/tmp}/xlings-gfx}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INPUTS="${XLINGS_GFX_INPUTS:-$HERE/../inputs.txt}"
JOBS="${JOBS:-$(nproc)}"
LINK_JOBS="${LINK_JOBS:-4}"
# build-in-subos.sh's checks read these from the environment.
export XLINGS_HOME="$XHOME" XLINGS_GFX_SUBOS="$SUBOS_NAME" XLINGS_GFX_WORK="$WORK"

log()  { echo "[llvm-family] $*"; }
fail() { echo "[llvm-family] FAIL: $*" >&2; exit 1; }
skip() { echo "[llvm-family] SKIP: $*" >&2; exit 3; }

[[ -d "$SUBOS" ]] || skip "subos '$SUBOS_NAME' not found — xlings subos new $SUBOS_NAME"
# shellcheck source=arch.sh
. "$HERE/arch.sh"
ARCH="$(subos_arch "$SUBOS")" || skip "cannot tell which architecture subos '$SUBOS_NAME' is for"
case "$ARCH" in
  x86_64|aarch64) ;;
  *) skip "the family is built for linux x86_64 or aarch64, not '$ARCH'" ;;
esac
command -v patchelf >/dev/null || skip "no patchelf (xlings install patchelf)"
command -v python3 >/dev/null || skip "no python3"
mkdir -p "$WORK/src" "$WORK/dist"

# Disk, before anything long starts: the object tree is 15-20 GB.
need_gb="${NEED_GB:-30}"
avail_gb=$(( $(df -P "$WORK" | awk 'NR==2{print $4}') / 1048576 ))
[[ $avail_gb -ge $need_gb ]] || skip "only ${avail_gb}GB free where the build would go; need ~${need_gb}GB"

CMAKE="$SUBOS/bin/cmake"; [[ -x "$CMAKE" ]] || CMAKE="$(command -v cmake)" || skip "no cmake"
NINJA="$SUBOS/bin/ninja"; [[ -x "$NINJA" ]] || NINJA="$(command -v ninja)" || skip "no ninja"
BUILD_CC="$SUBOS/bin/gcc"
BUILD_CXX="$SUBOS/bin/g++"
[[ -x "$BUILD_CC" && -x "$BUILD_CXX" ]] || skip "no gcc/g++ in subos '$SUBOS_NAME'"
export PATH="$SUBOS/bin:$PATH"

cc_ver="$("$BUILD_CC" -dumpfullversion 2>/dev/null || echo unknown)"
case "$ARCH:$cc_ver" in
  x86_64:15.*)    log "compiler gcc $cc_ver" ;;
  aarch64:16.2.*) log "compiler gcc $cc_ver (aarch64 has no gcc 15 in the index; 16.2.0 is libllvm 20.1.7's aarch64 compiler)" ;;
  x86_64:*)       skip "subos gcc is $cc_ver; the x86_64 build wants 15.x (xlings use gcc 15.1.0): 16.x ICEs on AMDGPUAsmParser.cpp" ;;
  aarch64:*)      skip "subos gcc is $cc_ver; the aarch64 build wants 16.2.x (the index's oldest aarch64 gcc)" ;;
esac
# #560 precondition, checked on the compiler's behaviour (see build-llvm-dev.sh).
__probe="$WORK/src/.llvm-family-cxx-probe.cpp"
printf '#include <ext/concurrence.h>\nint main(){return 0;}\n' > "$__probe"
"$BUILD_CXX" -std=c++17 -fno-exceptions -c "$__probe" -o /dev/null 2>"$__probe.log" \
    || { cat "$__probe.log" >&2; fail "g++ $cc_ver cannot compile <ext/concurrence.h> (openxlings/xim-pkgindex#560)"; }
rm -f "$__probe" "$__probe.log"

# ── source, by digest ───────────────────────────────────────────────────
SRC="$WORK/src/llvm-$VERSION"
TARBALL="$WORK/src/llvm-project-$VERSION.src.tar.xz"
want="$(awk -v v="$VERSION" '$1 == "llvm-project" && $2 == v { print $3 }' "$INPUTS")"
[[ -n "$want" ]] || fail "no digest for llvm-project $VERSION in $INPUTS"
if [[ ! -d "$SRC" ]]; then
    [[ -f "$TARBALL" ]] || {
        log "fetching llvm-project $VERSION"
        curl -fsSL --retry 3 -o "$TARBALL" \
          "https://github.com/llvm/llvm-project/releases/download/llvmorg-$VERSION/llvm-project-$VERSION.src.tar.xz" \
          || fail "download failed"
    }
    echo "$want  $TARBALL" | sha256sum -c - >/dev/null 2>&1 || fail "$TARBALL is not the source $INPUTS records"
    log "extracting"
    mkdir -p "$SRC"
    tar xf "$TARBALL" -C "$SRC" --strip-components=1 || fail "extract failed"
fi

PREFIX="$WORK/dist/llvm-dev-$VERSION"
BUILD="$WORK/src/llvm-$VERSION-build"
# XLINGS_GFX_REUSE_BUILD=1 keeps a build tree that is there (ninja then does
# nothing) and runs the install and everything after it again: a failure of the
# packaging steps must not cost the hour of the compile.
rm -rf "$PREFIX"
if [[ "${XLINGS_GFX_REUSE_BUILD:-0}" == 1 && -f "$BUILD/build.ninja" ]]; then
    log "reusing the build tree"
else
    rm -rf "$BUILD"
fi
mkdir -p "$PREFIX" "$BUILD"

# ── configure ───────────────────────────────────────────────────────────
# Off, each for the reason build-libllvm.sh gives: terminfo, libedit, xml2, zlib,
# zstd and libpfm are closure cost with no consumer; curl and httplib are what
# LLVM 21+ probes for debuginfod, and a probe that finds the host's is an input
# the payload then needs (the input check below fails a build that has one).
if [[ ! -f "$BUILD/build.ninja" ]]; then
log "configuring ($SERIES: X86;AMDGPU;SPIRV, clang, shared libLLVM and libclang-cpp)"
"$CMAKE" -S "$SRC/llvm" -B "$BUILD" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_C_COMPILER="$BUILD_CC" \
  -DCMAKE_CXX_COMPILER="$BUILD_CXX" \
  -DCMAKE_MAKE_PROGRAM="$NINJA" \
  -DCMAKE_INSTALL_PREFIX="$PREFIX" \
  -DCMAKE_INSTALL_RPATH='$ORIGIN/../lib' \
  -DCMAKE_BUILD_WITH_INSTALL_RPATH=ON \
  -DLLVM_ENABLE_PROJECTS="clang" \
  -DLLVM_TARGETS_TO_BUILD="X86;AMDGPU;SPIRV" \
  -DLLVM_BUILD_LLVM_DYLIB=ON \
  -DLLVM_LINK_LLVM_DYLIB=ON \
  -DCLANG_LINK_CLANG_DYLIB=ON \
  -DLLVM_ENABLE_RTTI=ON \
  -DLLVM_ENABLE_TERMINFO=OFF \
  -DLLVM_ENABLE_LIBEDIT=OFF \
  -DLLVM_ENABLE_LIBXML2=OFF \
  -DLLVM_ENABLE_ZLIB=OFF \
  -DLLVM_ENABLE_ZSTD=OFF \
  -DLLVM_ENABLE_LIBPFM=OFF \
  -DLLVM_ENABLE_CURL=OFF \
  -DLLVM_ENABLE_HTTPLIB=OFF \
  -DLLVM_ENABLE_Z3_SOLVER=OFF \
  -DLLVM_INCLUDE_TESTS=OFF \
  -DLLVM_INCLUDE_EXAMPLES=OFF \
  -DLLVM_INCLUDE_BENCHMARKS=OFF \
  -DLLVM_INCLUDE_DOCS=OFF \
  -DCLANG_INCLUDE_TESTS=OFF \
  -DLLVM_PARALLEL_LINK_JOBS="$LINK_JOBS" \
  >"$BUILD/configure.log" 2>&1 || { tail -30 "$BUILD/configure.log"; fail "configure"; }
fi

log "building with $JOBS jobs (this is the long part)"
"$NINJA" -C "$BUILD" -j"$JOBS" >"$BUILD/build.log" 2>&1 \
  || { tail -40 "$BUILD/build.log"; fail "build"; }
"$NINJA" -C "$BUILD" install >>"$BUILD/build.log" 2>&1 || { tail -20 "$BUILD/build.log"; fail "install"; }

# The input check: nothing the build was configured against came from outside
# the home (build-in-subos.sh; the same gate libllvm passes).
bash "$HERE/build-in-subos.sh" --name llvm-dev --check-inputs "$BUILD" || fail "the input check"

# ── the kit is what a consumer asks for ─────────────────────────────────
# Asserted by name, the way consumers ask: a missing one otherwise surfaces in
# the consumer's configure, naming the consumer.
for f in bin/llvm-config bin/clang lib/libLLVM.so lib/libclang-cpp.so \
         lib/cmake/llvm/LLVMConfig.cmake lib/cmake/clang/ClangConfig.cmake \
         include/llvm/IR/Module.h include/clang/Basic/Version.h; do
    [[ -e "$PREFIX/$f" ]] || fail "the kit has no $f"
done
SO="$(find "$PREFIX/lib" -maxdepth 1 -name 'libLLVM.so.*' ! -type l | head -1)"
[[ -n "$SO" ]] || fail "no libLLVM.so.<version> was installed"
"$PREFIX/bin/llvm-config" --version | grep -qx "$VERSION" || fail "llvm-config does not report $VERSION"
"$PREFIX/bin/llvm-config" --has-rtti | grep -qx YES || fail "the kit has no RTTI (consumers that instantiate llvm::cl::opt would not link)"
"$PREFIX/bin/llvm-config" --targets-built | tr ' ' '\n' | grep -qx SPIRV || fail "the kit has no SPIRV target"
"$PREFIX/bin/llvm-config" --targets-built | tr ' ' '\n' | grep -qx AMDGPU || fail "the kit has no AMDGPU target"

# ── the kit runs, as built ──────────────────────────────────────────────
# Before the rewrite below: the tools are still linked to the loader and the
# libraries of this build home, which is what lets them run here.
"$PREFIX/bin/llvm-config" --version | grep -qx "$VERSION" || fail "llvm-config does not report $VERSION"
"$PREFIX/bin/clang" --version | head -1 | grep -q "$VERSION" || fail "clang does not report $VERSION"

# ── what it needs of the runtime, measured ──────────────────────────────
# The newest symbol version of each family anywhere in the payload: the floor
# of the xpkg's deps (glibc, gcc-runtime) is these numbers, not a guess.
vers="$(find "$PREFIX" -type f ! -type l -exec sh -c 'head -c4 "$1" | grep -q ELF && readelf -V --wide "$1" 2>/dev/null' _ {} \; || true)"
newest() { grep -oE "${1}_[0-9.]+" <<<"$vers" | sort -t_ -k2 -V -u | tail -1; }
need_glibc="$(newest GLIBC)"; need_glibcxx="$(newest GLIBCXX)"; need_cxxabi="$(newest CXXABI)"; need_gcc="$(newest GCC)"
log "needs: ${need_glibc:-none} ${need_glibcxx:-none} ${need_cxxabi:-none} ${need_gcc:-none}"
rtver() { ls "$XHOME/data/xpkgs/xim-x-$1" 2>/dev/null | sort -V | tail -1; }
provenance_text() {   # <what> <payload note>
    cat <<PROV
$1 $VERSION for linux-$ARCH: $2

source:    llvm-project release llvmorg-$VERSION, llvm-project-$VERSION.src.tar.xz, sha256 $want (tools/res/inputs.txt)
script:    tools/res/graphics/build-llvm-family.sh
config:    Release; LLVM_ENABLE_PROJECTS=clang; LLVM_TARGETS_TO_BUILD=X86;AMDGPU;SPIRV;
           LLVM_BUILD_LLVM_DYLIB=ON LLVM_LINK_LLVM_DYLIB=ON CLANG_LINK_CLANG_DYLIB=ON; RTTI on;
           terminfo, libedit, libxml2, zlib, zstd, libpfm, curl, httplib, z3 off; no tests, examples, docs
toolchain: gcc $cc_ver, cmake $("$CMAKE" --version | sed -n '1s/[^0-9]*//p'), ninja $("$NINJA" --version),
           in an xlings SubOS of xlings $("$XHOME/bin/xlings" --version 2>/dev/null | sed -n '1s/[^0-9]*//p');
           glibc $(rtver glibc) (the sysroot) and the libstdc++ of that gcc, from the index
needs:     ${need_glibc:-none}, ${need_glibcxx:-none}, ${need_cxxabi:-none}, ${need_gcc:-none} (the newest symbol version in the payload)
checks:    no input from outside the home (build-in-subos.sh --check-inputs); no build-machine path in any file
           (scrub-builder-paths.py, neutralize-build-paths.py); rpath is \$ORIGIN only; the tools ran as built
PROV
}
provenance_text llvm-dev "the LLVM and Clang development kit (shared libLLVM and libclang-cpp, headers, lib/cmake/llvm and clang, llvm-config)" > "$PREFIX/README.provenance"

# ── keep the machine out ────────────────────────────────────────────────
# The toolchain's compiler wrapper links every program with the rpath of the
# home's glibc and gcc-runtime (and its subos lib) ahead of the one CMake asked
# for. Only the $ORIGIN entries are the payload's: an install writes the rest
# from the dependencies the xpkg declares.
n=0
while IFS= read -r -d '' f; do
    [[ "$(head -c4 "$f")" == $'\x7fELF' ]] || continue
    rp="$(patchelf --print-rpath "$f" 2>/dev/null || true)"
    [[ -n "$rp" ]] || continue
    keep="$(printf '%s' "$rp" | tr ':' '\n' | grep -F '$ORIGIN' | paste -sd: - || true)"
    [[ "$keep" == "$rp" ]] && continue
    if [[ -n "$keep" ]]; then patchelf --set-rpath "$keep" "$f"; else patchelf --remove-rpath "$f"; fi
    n=$((n + 1))
done < <(find "$PREFIX" -type f ! -type l -print0)
log "rpath: dropped the build home's entries from $n file(s)"

needles=("$SRC" "$BUILD" "$WORK" "$XHOME" "$HOME")
# In this order: the scrub first (it re-points PT_INTERP at the standard loader
# and blanks dead .dynstr strings; a same-length rewrite of the loader's path
# would leave a loader that does not exist), then the rewrite of what is left
# (the source and build directories llvm-config records), then the scrub again
# as the gate: it exits 1 if any file still names the machine.
python3 -I "$HERE/scrub-builder-paths.py" "$PREFIX" "${needles[@]}" >/dev/null || true
python3 -I "$HERE/neutralize-build-paths.py" "$PREFIX" "${needles[@]}" || fail "neutralizing build paths"
python3 -I "$HERE/scrub-builder-paths.py" "$PREFIX" "${needles[@]}" || fail "the payload still names the build machine"
bash "$HERE/build-in-subos.sh" --name llvm-dev --check-payload "$PREFIX" || fail "the payload check"

# ── the run-time half: the library alone ────────────────────────────────
RT="$WORK/payload/libllvm-$VERSION"
rm -rf "$RT"; mkdir -p "$RT/lib"
cp -a "$PREFIX"/lib/libLLVM.so* "$RT/lib/"
provenance_text libllvm "libLLVM.so of the llvm-dev kit of the same build, copied byte for byte (the run-time half of the pair)" > "$RT/README.provenance"
# It needs nothing the build home has: $ORIGIN, as build-libllvm.sh leaves it.
patchelf --set-rpath '$ORIGIN' "$RT/lib/$(basename "$SO")" 2>/dev/null || true
cmp -s <(readelf -d "$RT/lib/$(basename "$SO")" | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p' | sort) \
       <(readelf -d "$SO" | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p' | sort) || fail "the run-time library's closure changed"
python3 -I "$HERE/scrub-builder-paths.py" "$RT" "${needles[@]}" >/dev/null || true
python3 -I "$HERE/scrub-builder-paths.py" "$RT" "${needles[@]}" || fail "libllvm names the build machine"
bash "$HERE/build-in-subos.sh" --name libllvm --check-payload "$RT" || fail "the libllvm payload check"

# ── package ─────────────────────────────────────────────────────────────
KIT_OUT="$WORK/dist/llvm-dev-$VERSION-linux-$ARCH.tar.gz"
RT_OUT="$WORK/dist/libllvm-$VERSION-linux-$ARCH.tar.gz"
log "packaging"
tar czf "$KIT_OUT" -C "$WORK/dist" "llvm-dev-$VERSION" || fail "tar failed"
tar czf "$RT_OUT" -C "$WORK/payload" "libllvm-$VERSION" || fail "tar failed"
for f in "$KIT_OUT" "$RT_OUT"; do
    (cd "$(dirname "$f")" && sha256sum "$(basename "$f")" > "$(basename "$f").sha256")
    log "  $f  ($(du -h "$f" | cut -f1))"
    log "  sha256 $(cut -d' ' -f1 "$f.sha256")"
done

[[ "${XLINGS_GFX_KEEP_BUILD:-0}" == 1 ]] || rm -rf "$BUILD"
log "done"
