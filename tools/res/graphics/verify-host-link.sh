#!/usr/bin/env bash
# Verify nvidia-gl-host-link end to end: EGL and GLX both render on the host's
# NVIDIA GPU, through OUR glvnd and the host's driver, with no LD_LIBRARY_PATH.
#
# What this checks that a renderer string alone cannot:
#
#   1. PROVENANCE. `glxinfo` inside a subos prints the NVIDIA renderer even
#      when every object came from /usr/lib -- the host binary under the host
#      loader. Measured 2026-08-06. So each probe reports the path of every
#      GL object it mapped, and this script asserts that the dispatch library
#      is a payload of this home and the vendor is the host's own file.
#   2. BOTH ENTRY POINTS. glvnd dlopens each vendor library by name, so EGL
#      and GLX are separate load-chain roots; both are exercised.
#   3. THE CACHE, NOT A SEARCH PATH. The host link package declares its
#      directory (`exports.runtime.host_libdirs`); xlings writes it, with the
#      package's runtime closure, into the loader's cache of the home's glibc
#      payload (xlings design 2026-12-18 D165-D167). The probes link as a
#      consumer does -- DT_RUNPATH naming only our own libraries, the home's
#      ABI loader as PT_INTERP, no LD_LIBRARY_PATH -- so what reaches the
#      driver is the cache, and nothing else can.
#
# Usage: verify-host-link.sh <XLINGS_HOME> [subos]
# Requires: the home already has nvidia-gl-host-link installed (xlings
# 2026.12.18.1 or later), an X server on $DISPLAY, and an NVIDIA driver on the host.
#
# Exit codes follow .agents/tools/README.md: 0 proven, 1 broken, 2 inconclusive,
# 3 could-not-run.
set -euo pipefail

# DT_RUNPATH, the default -- NOT --disable-new-dtags.
#
# These probes used to pass `-Wl,--disable-new-dtags`, which emits DT_RPATH.
# DT_RPATH is searched TRANSITIVELY up the load chain, so the probe's own
# rpath ended up serving glvnd's dlopen of the vendor from inside
# libGLX.so.0. That works, and no real consumer does it: every build system
# emits plain `-Wl,-rpath` with the modern default, which is DT_RUNPATH, and
# DT_RUNPATH is not transitive. So every green GLX check here was bought with
# a flag nobody passes -- openxlings/xlings#525, where mcpp's imgui template
# got "GLX: No GLXFBConfigs returned" on a host whose own glxinfo was fine.
#
# Vendor reachability now lives where it belongs: libglvnd's own libGLX.so.0
# carries $ORIGIN/glx-vendor. These probes therefore link the way a real
# consumer links, and a failure here is a real failure.
#
# XLINGS_GFX_LEGACY_DTAGS=1 restores the old flag. Keep it for diagnosis
# only: if the legacy build passes and the default one fails, the vendor
# directory is the thing that is broken, not the rest of the stack.
#
# An `if`, not `[[ ... ]] && ...`: this script runs under `set -e`, where a
# top-level test that evaluates false is a failing command and kills the whole
# script with no output at all.
DTAGS=()
if [[ -n "${XLINGS_GFX_LEGACY_DTAGS:-}" ]]; then
  DTAGS=(-Wl,--disable-new-dtags)
fi

HOME_DIR="${1:?usage: verify-host-link.sh <XLINGS_HOME> [subos]}"
SUBOS="${2:-default}"
SYS="$HOME_DIR/subos/$SUBOS"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT

pass=0; fail=0; skipped=0
ok()   { echo "  ✓ $*"; pass=$((pass+1)); }
bad()  { echo "  ✗ $*"; fail=$((fail+1)); }
# A check that did not run is its own outcome, counted and reported in the
# verdict. Before this, three places in this script skipped in a `·` line that
# the summary never mentioned -- so "PASS: 12 checks" was compatible with two of
# them never having executed.
skip() { echo "  ! $*"; skipped=$((skipped+1)); }
sect() { echo; echo "── $* ─────────────────────────────"; }

XB="${XLINGS_BIN:-}"
[[ -n "$XB" ]] || XB="$(command -v xlings)"

# NOT `gcc` off PATH. In a shell that has xlings on PATH, `gcc` is an xlings
# shim and resolves to whatever toolchain is selected -- measured here as a
# musl gcc, whose output segfaults the moment it touches the glibc-linked
# vendor. The probes must be built by a compiler that produces host-ABI
# objects, so name it explicitly and let the caller override.
CC="${CC:-}"
if [[ -z "$CC" ]]; then
  for c in /usr/bin/gcc /usr/bin/cc /usr/bin/clang; do
    [[ -x "$c" ]] && { CC="$c"; break; }
  done
fi
# 3, not 2: no compiler means no probe was ever built, which is a property of
# this machine and not an ambiguous result. verify-stack.sh called this in an
# `if`, so the old 2 landed in the else branch and painted the NVIDIA cell red.
[[ -n "$CC" ]] || { echo "no host compiler (/usr/bin/gcc); set CC=" >&2; exit 3; }

# patchelf reads the artifact in checks 0 and 4, and its absence is not visible
# in either of their results: `patchelf --print-needed | grep -q '^/'` on a
# missing patchelf greps empty input, answers no, and check 4 then prints
# ✓ host vendor libraries are untouched having examined nothing. Probe once and
# route both to `skip`.
HAVE_PATCHELF=1; command -v patchelf >/dev/null 2>&1 || HAVE_PATCHELF=0

# The loader a toolchain of this home writes as PT_INTERP: the ABI link. The cache is read from
# `<its directory>/../etc/ld.so.cache`, which for this spelling is `$HOME_DIR/abi/etc/ld.so.cache`.
ABI_LOADER="$HOME_DIR/abi/linux-x86_64-glibc/ld-linux-x86-64.so.2"
[[ -e "$ABI_LOADER" ]] || { echo "no ABI loader at $ABI_LOADER (a glibc payload is not installed)" >&2; exit 3; }

# Headers come from the payloads, not the sysroot: the subos's own
# `usr/include` is glibc's, and libglvnd's EGL/GL headers are not linked into
# it. Resolve them where they actually are.
GLVND_INC="$(find "$HOME_DIR/data/xpkgs" -maxdepth 4 -type d -path '*libglvnd*/include' | head -1)"

echo "home:  $HOME_DIR"
echo "subos: $SUBOS"
echo "cc:    $CC"

sect "0. the payload's entry points are the host's driver files, and the loader's cache serves them"
NVLIB="$(find "$HOME_DIR/data/xpkgs" -maxdepth 3 -type d -path '*nvidia-gl-host-link*/lib' | head -1)"
if [[ -z "$NVLIB" ]]; then
  bad "nvidia-gl-host-link is not installed in this home"
else
  for f in libEGL_nvidia.so.0 libGLX_nvidia.so.0 libGLESv1_CM_nvidia.so.1 libGLESv2_nvidia.so.2; do
    if [[ ! -e "$NVLIB/$f" ]]; then
      skip "$f absent on this host — that entry point is unproven"
    elif [[ -L "$NVLIB/$f" ]]; then
      ok "$f is a link to $(readlink "$NVLIB/$f")"
    else
      bad "$f is a real file: a wrapper library of nvidia-gl-host-link 0.1.x, not the link of 0.2.0 — reinstall the package"
    fi
  done
  # The cache of the glibc payload the home's ABI link names (xlings::abi::host_cache).
  CACHE="$HOME_DIR/abi/etc/ld.so.cache"
  if [[ ! -e "$CACHE" ]]; then
    bad "no loader cache at $CACHE — run \`xlings self doctor --fix\`"
  else
    LDCONFIG="$(dirname "$(dirname "$(readlink -f "$CACHE")")")/sbin/ldconfig"
    if [[ ! -x "$LDCONFIG" ]]; then
      skip "no sbin/ldconfig beside the cache's payload — what the cache holds is not read"
    else
      listed="$("$LDCONFIG" -p -C "$CACHE" 2>/dev/null || true)"
      grep -qF "=> $NVLIB/libEGL_nvidia.so.0" <<<"$listed" \
        && ok "the loader's cache serves $NVLIB" \
        || bad "the loader's cache does not list $NVLIB/libEGL_nvidia.so.0 — run \`xlings self doctor --fix\`"
    fi
  fi
fi

sect "1. EGL renders a pixel, through our payload"
if [[ -e "$SYS/lib/libEGL.so.1" ]]; then
  # Build against the subos, run under the home's ABI loader; DT_RUNPATH names
  # only our own libraries, the cache serves the vendor.
  if "$CC" -O0 -o "$WORK/glprobe" "$HERE/glprobe.c" \
        ${GLVND_INC:+-I"$GLVND_INC"} -L"$SYS/lib" -lEGL -lGL \
        -Wl,--dynamic-linker="$ABI_LOADER" \
        -Wl,-rpath,"$SYS/lib" "${DTAGS[@]}" 2>"$WORK/egl.build"; then
    out="$(env -u LD_LIBRARY_PATH "$WORK/glprobe" 2>&1 || true)"
    grep -q "^RESULT=ok" <<<"$out" && ok "EGL rendered ($(grep -m1 '^PIXEL=' <<<"$out"))" \
      || bad "EGL: $(grep -m1 '^RESULT=' <<<"$out" || echo 'no RESULT line')"
    grep -qi "GL_RENDERER=.*NVIDIA" <<<"$out" \
      && ok "EGL renderer: $(grep -m1 -i '^GL_RENDERER=' <<<"$out")" \
      || bad "EGL renderer is not NVIDIA: $(grep -m1 -i '^GL_RENDERER=' <<<"$out" || echo '(none)')"
    grep -q "^LOADED=$HOME_DIR/.*/libEGL\.so\.[0-9]" <<<"$out" \
      && ok "EGL dispatch is ours ($(grep -m1 "^LOADED=$HOME_DIR/.*/libEGL\.so\." <<<"$out" | sed 's/^LOADED=//'))" \
      || bad "EGL dispatch is not a payload of this home — this is the host's EGL under the host's loader"
    grep -Eq "^LOADED=/.*/libEGL_nvidia\.so\.[0-9]+" <<<"$out" && ! grep -q "^LOADED=$HOME_DIR/.*libEGL_nvidia" <<<"$out" \
      && ok "the EGL vendor is the host's own: $(grep -m1 -E '^LOADED=/.*/libEGL_nvidia\.so\.[0-9]+' <<<"$out" | sed 's/^LOADED=//')" \
      || bad "the host's EGL vendor was not mapped — $(grep -m1 'LOADED=.*EGL_nvidia' <<<"$out" || echo 'no nvidia vendor at all')"
  else
    bad "EGL probe did not build: $(tail -1 "$WORK/egl.build")"
  fi
else
  bad "no libEGL.so.1 in $SYS/lib"
fi

sect "2. GLX renders, through our payload"
if [[ -z "${DISPLAY:-}" ]]; then
  skip "DISPLAY unset, GLX skipped — this leaves the GLX entry point unproven"
else
  if "$CC" -O0 -o "$WORK/glxprobe" "$HERE/glxprobe.c" -ldl \
        -Wl,--dynamic-linker="$ABI_LOADER" \
        -Wl,-rpath,"$SYS/lib" "${DTAGS[@]}" 2>"$WORK/glx.build"; then
    out="$(env -u LD_LIBRARY_PATH "$WORK/glxprobe" 2>&1 || true)"
    grep -qi "GLX GL_RENDERER:.*NVIDIA" <<<"$out" \
      && ok "GLX renderer: $(grep -m1 'GLX GL_RENDERER:' <<<"$out" | sed 's/.*: //')" \
      || bad "GLX renderer is not NVIDIA: $(grep -m1 'GLX GL_RENDERER:' <<<"$out" || echo '(none)')"
    grep -q "^GLX LOADED $HOME_DIR/.*/libGLX\.so\.[0-9]" <<<"$out" \
      && ok "GLX dispatch is ours" \
      || bad "GLX dispatch is not a payload of this home — this is the host's GLX under the host's loader"
    grep -Eq "^GLX LOADED /.*/libGLX_nvidia\.so\.[0-9]+" <<<"$out" && ! grep -q "^GLX LOADED $HOME_DIR/.*libGLX_nvidia" <<<"$out" \
      && ok "the GLX vendor is the host's own: $(grep -m1 -E '^GLX LOADED /.*/libGLX_nvidia\.so\.[0-9]+' <<<"$out" | sed 's/^GLX LOADED //')" \
      || bad "the host's GLX vendor was not mapped — $(grep -m1 'LOADED.*GLX_nvidia' <<<"$out" || echo 'no nvidia vendor at all')"
  else
    bad "GLX probe did not build: $(tail -1 "$WORK/glx.build")"
  fi
fi

sect "3. no LD_LIBRARY_PATH is doing the work"
envout="$("$XB" subos use "$SUBOS" --cmd 'echo "LLP=[${LD_LIBRARY_PATH}]"' 2>/dev/null | grep -m1 '^LLP=' || echo 'LLP=[?]')"
[[ "$envout" == "LLP=[]" ]] && ok "LD_LIBRARY_PATH is empty in the subos" \
  || bad "the subos sets $envout — the results above do not isolate the cache"

sect "4. the host's driver files were not modified"
# The vendor directory is PROBED, not written down.
#
# This used to say `/usr/lib/x86_64-linux-gnu/$f` with `[[ -e "$p" ]] || continue`
# -- the Debian multiarch path, skipped in silence everywhere else. On Fedora,
# RHEL or SUSE (64-bit in /usr/lib64) and on Arch (64-bit in /usr/lib) the check
# therefore examined NOTHING and still printed a ✓ and counted toward PASS.
# That is the same layout assumption as mcpp#352, one layer worse: this file
# exists to prove something.
#
# Same three rules as libs/hostlib.lua, in shell: `ldconfig -p` with the ABI
# token first, then the three layouts, ELF class checked, first hit wins.
host_vendor_dir() {
  local soname="$1" p d
  while read -r p; do
    [[ -f "$p" ]] || continue
    [[ "$(od -An -tu1 -j4 -N1 "$p" 2>/dev/null | tr -d ' ')" == 2 ]] || continue
    dirname "$p"; return 0
  done < <(ldconfig -p 2>/dev/null \
             | awk -v s="$soname" 'index($0, s) && /x86-64/ {print $NF}')
  for d in /usr/lib/x86_64-linux-gnu /lib/x86_64-linux-gnu \
           /usr/lib64 /lib64 /usr/lib /lib; do
    p="$d/$soname"
    [[ -f "$p" ]] || continue
    [[ "$(od -An -tu1 -j4 -N1 "$p" 2>/dev/null | tr -d ' ')" == 2 ]] || continue
    echo "$d"; return 0
  done
  return 1
}

NVHOST="$(host_vendor_dir libGLX_nvidia.so.0 || true)"
if [[ -z "$NVHOST" ]]; then
  # NOT a silent skip. A run that could not find the host's vendor cannot make
  # any claim about it, and saying nothing reads identically to "checked, fine".
  skip "no 64-bit host NVIDIA vendor found — check 4 NOT PERFORMED"
elif [[ $HAVE_PATCHELF -eq 0 ]]; then
  skip "no patchelf — check 4 NOT PERFORMED (an unreadable DT_NEEDED reads exactly like a clean one)"
else
  echo "  · host vendor dir: $NVHOST"
  hostbad=0
  for f in libEGL_nvidia.so.0 libGLX_nvidia.so.0; do
    p="$NVHOST/$f"
    [[ -e "$p" ]] || continue
    # An interposer written over a followed symlink would land HERE. The shape
    # is the check: the host's vendor names its own private libs, never an
    # absolute path into a store.
    if patchelf --print-needed "$p" 2>/dev/null | grep -q '^/'; then
      bad "$p has an absolute DT_NEEDED — it was overwritten"
      hostbad=1
    fi
  done
  [[ $hostbad -eq 0 ]] && ok "host vendor libraries are untouched"
fi

sect "5. Vulkan enumerates the GPU through the manifest"
# The driver opens libnvidia-eglcore and libnvidia-glvkspirv by bare name: only the loader's cache
# serves them (xim-pkgindex#1152). Without it vkCreateInstance answers -9.
VKH="$(find "$HOME_DIR/data/xpkgs" -maxdepth 4 -type d -path '*vulkan-headers*/include' | head -1)"
VKL="$(find "$HOME_DIR/data/xpkgs" -maxdepth 3 -type d -path '*vulkan-loader*/lib' | head -1)"
ICD="$SYS/share/vulkan/icd.d/10_nvidia.json"
if [[ -z "$VKH" || -z "$VKL" ]]; then
  skip "no xim:vulkan-loader and xim:vulkan-headers in this home (xlings install xim:vulkan-loader xim:vulkan-headers) — Vulkan unproven"
elif [[ ! -e "$ICD" ]]; then
  skip "no $ICD — the host link wrote no Vulkan manifest, Vulkan unproven"
elif "$CC" -O0 -o "$WORK/vkprobe" "$HERE/vkprobe.c" -I"$VKH" -ldl \
        -Wl,--dynamic-linker="$ABI_LOADER" -Wl,-rpath,"$VKL" 2>"$WORK/vk.build"; then
  out="$(env -i HOME="$WORK" VK_DRIVER_FILES="$ICD" "$WORK/vkprobe" 2>&1 || true)"
  if grep -q "^RESULT=ok" <<<"$out" && grep -q "vendor=0x10de" <<<"$out"; then
    ok "Vulkan: $(grep -m1 '^DEVICE=' <<<"$out" | sed 's/^DEVICE=//')"
  else
    bad "Vulkan: $(grep -m1 '^RESULT=' <<<"$out" || echo 'no RESULT line') — without the cache this is vkCreateInstance=-9"
  fi
else
  bad "Vulkan probe did not build: $(tail -1 "$WORK/vk.build")"
fi

echo
# Skips are reported in the verdict, not only next to the check they replaced.
# A reader who sees "PASS: 12 checks" and does not scroll up must still learn
# that one of them did not happen.
if [[ $skipped -gt 0 ]]; then
  echo "NOT PERFORMED: $skipped check(s) — see the ! lines above"
fi
if [[ $fail -eq 0 && $pass -eq 0 ]]; then
  # Nothing failed because nothing ran. "PASS: 0 checks" is the whole bug class
  # in one line, so this is a 3 and the caller must render it as not-run.
  echo "NOT RUN: 0 checks executed, $skipped not performed"
  exit 3
elif [[ $fail -eq 0 ]]; then
  echo "PASS: $pass checks$([[ $skipped -gt 0 ]] && echo ", $skipped not performed")"
  exit 0
else
  echo "FAIL: $fail failed, $pass passed$([[ $skipped -gt 0 ]] && echo ", $skipped not performed")"
  exit 1
fi
