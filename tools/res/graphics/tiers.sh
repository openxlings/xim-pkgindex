#!/usr/bin/env bash
# The graphics-stack build order, as data.
#
# Design: xlings/.agents/docs/2026-08-05-graphics-stack-ecosystem-closure.md §4
#
# Order is a dependency order, not a preference: libXau's headers come from
# xorgproto, libxcb's protocol descriptions from xcb-proto, libX11 from libxcb,
# and mesa from all of it. Building out of order fails at configure — which is
# the intended behaviour, since PKG_CONFIG_LIBDIR points only at the subos and
# a missing dependency cannot be silently satisfied by the host.
#
# Usage:  tiers.sh [TH|T0|T1|T2|T3|T4|T5|all] [--to <name>] [--skip '<names>']
#
#   --to    stop once <name> is built: res-build builds a package with
#           everything before it, in one SubOS (tools/res/graphics/res.sh)
#   --skip  leave these out (what the package asked for does not need them)
#
# The architecture is the SubOS's (arch.sh). Where the two differ, this file
# says so: T0 and libllvm are built here only on aarch64, and mesa's drivers
# are not the same set (T5).
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# The two programs this file drives. Overridable so the ORDER - the part a
# test can check in milliseconds and a build cannot - is testable without a
# SubOS, network or Docker: tests/test_res_tiers.py drives this file with
# fakes that record their arguments.
BUILD="${XLINGS_GFX_BUILD:-$HERE/build-in-subos.sh}"
REPACK="${XLINGS_GFX_REPACK:-$HERE/repack-upstream-deb.sh}"
SUBOS="${XLINGS_HOME:-$HOME/.xlings}/subos/${XLINGS_GFX_SUBOS:-gfxbuild}"
# shellcheck source=arch.sh
. "$HERE/arch.sh"
ARCH="$(subos_arch "$SUBOS")" || exit 3

# TH -- the programs a build runs: the generators, the macro processor, the
# .pc lookup, patch. Built first, in every run, from upstream's release.
#
# Until this tier existed each of them came from the container's package
# manager, at whatever version that repository served on the day. The build
# was then reproducible only by accident. Their payloads are the packages of
# the same names (xim-pkgindex design
# .agents/docs/2026-12-09-graphics-gtk4-stack-closure-design.md, 1.4).
#
# Order: bison runs m4, so m4 is first. Each of the others needs a compiler,
# make and a POSIX shell only -- every one ships the sources its own generator
# would write (bison: src/parse-gram.c, flex: src/parse.c and src/scan.c).
#
# `M4=m4` (bison, flex): the name, not the path. Left alone, configure bakes
# the absolute path of the m4 it found into the program: under /w/xh here,
# which the payload check refuses, and nobody's path on any other machine.
# With a name, the program looks m4 up on PATH.
#
# --disable-nls: the translations want msgfmt, which is not here, and a build
# that follows what happens to be installed is what this tier ends.
# --disable-mpfr (gawk): same reason; the arbitrary-precision path is off.
#
# bzip2 is the one Makefile-only source in this tree, and its upstream
# Makefile builds no shared library: patches/bzip2-1.0.8-shared-library.patch
# adds one from the same objects. pkgconf installs one program; every build
# system asks for `pkg-config`, so patches/pkgconf-3.0.11-pkg-config-name.patch
# installs the second name beside it.
#
# `file` is a package and not a build input: no build here runs it, so
# res.sh skips it unless it is the target.
TH=(
  "m4|1.4.21|https://ftp.gnu.org/gnu/m4/m4-1.4.21.tar.xz|autotools|--disable-nls"
  "bison|3.8.2|https://ftp.gnu.org/gnu/bison/bison-3.8.2.tar.xz|autotools|--disable-nls M4=m4|m4"
  "flex|2.7.18|https://github.com/westes/flex/releases/download/v2.7.18/flex-2.7.18.tar.gz|autotools|--disable-nls M4=m4"
  "gawk|5.4.2|https://ftp.gnu.org/gnu/gawk/gawk-5.4.2.tar.xz|autotools|--disable-nls --disable-mpfr"
  "gperf|3.3|https://ftp.gnu.org/gnu/gperf/gperf-3.3.tar.gz|autotools|"
  # patch BEFORE the two entries whose sources are patched: the build applies
  # `patches/<name>-<version>-*.patch`, and the tool that applies them is
  # built here, not in the image (`patch` is not in the bootstrap apt set).
  # Measured: pkgconf failed with "1 patch(es) apply to pkgconf 3.0.11 but
  # `patch` is not available" while patch was two entries below it.
  "patch|2.8.1|https://ftp.gnu.org/gnu/patch/patch-2.8.1.tar.xz|autotools|"
  "pkgconf|3.0.11|https://github.com/pkgconf/pkgconf/releases/download/pkgconf-3.0.11/pkgconf-3.0.11.tar.xz|meson|"
  "bzip2|1.0.8|https://sourceware.org/pub/bzip2/bzip2-1.0.8.tar.gz|make|"
  "file|5.47|https://astron.com/pub/file/file-5.47.tar.gz|autotools|--disable-bzlib --disable-xzlib --disable-lzlib --disable-libseccomp|zlib"
)

# T0 -- what x86_64 takes from the index (expat, libffi and fontconfig there
# are repacks of a distribution's builds; freetype was built before this file
# knew it) and aarch64 builds, from upstream's release. libffi 3.4.4 makes
# libffi.so.8 alone; x86_64's repack also carries the .so.7 of libffi 3.3,
# which nothing in this stack links. freetype and fontconfig are cmake's
# (cmake-gui links them), built as x86_64's link: freetype on libc alone.
T0=(
  "expat|2.6.2|https://github.com/libexpat/libexpat/releases/download/R_2_6_2/expat-2.6.2.tar.xz|autotools|--without-docbook --without-examples --without-tests"
  "libffi|3.4.4|https://github.com/libffi/libffi/releases/download/v3.4.4/libffi-3.4.4.tar.gz|autotools|--disable-docs --disable-multi-os-directory"
  "freetype|2.13.2|https://download-mirror.savannah.gnu.org/releases/freetype/freetype-2.13.2.tar.xz|autotools|--without-zlib --without-bzip2 --without-png --without-harfbuzz --without-brotli"
  "fontconfig|2.15.0|https://www.freedesktop.org/software/fontconfig/release/fontconfig-2.15.0.tar.xz|autotools|--disable-docs --disable-cache-build --sysconfdir=/etc --localstatedir=/var"
)

# name|version|url|system|extra-args
T1=(
  "xorgproto|2024.1|https://xorg.freedesktop.org/archive/individual/proto/xorgproto-2024.1.tar.xz|meson|"
  "xcb-proto|1.17.0|https://xorg.freedesktop.org/archive/individual/proto/xcb-proto-1.17.0.tar.xz|autotools|"
  # xtrans is macros and headers only — no library is produced. libX11's
  # configure demands it by pkg-config name, so it is build-time but not
  # optional, and it is easy to leave out of a tier list derived from a
  # runtime closure: nothing loads it, so `strace` never sees it.
  "xtrans|1.5.2|https://xorg.freedesktop.org/archive/individual/lib/xtrans-1.5.2.tar.xz|autotools|"
  "libpciaccess|0.18.1|https://xorg.freedesktop.org/archive/individual/lib/libpciaccess-0.18.1.tar.xz|meson|"
  "libdrm|2.4.134|https://dri.freedesktop.org/libdrm/libdrm-2.4.134.tar.xz|meson|-Dintel=enabled -Dradeon=enabled -Damdgpu=enabled -Dnouveau=enabled -Dvalgrind=disabled -Dman-pages=disabled -Dtests=false"
  "libxshmfence|1.3.2|https://xorg.freedesktop.org/archive/individual/lib/libxshmfence-1.3.2.tar.xz|autotools|"
)

# libXtst and alsa-lib are here for the JDK, not for graphics: `libawt_xawt.so`
# has a hard DT_NEEDED on libXtst.so.6 and `libjsound.so` on libasound.so.2, and a
# PT_INTERP switch to our loader removes all host fallback -- so the JDK cannot be
# switched until its whole closure is ours (openxlings/xim-pkgindex#568).
#
# libXtst needs libXfixes AT BUILD TIME ONLY: `xi.pc` carries `Requires: xfixes`,
# and leaving it out of --deps fails configure with `Package 'xfixes', required by
# 'xi', not found` -- an error naming neither libXtst nor libXi. The payload does
# not link it, so the recipe does not declare it.
T2=(
  "alsa-lib|1.2.11|https://www.alsa-project.org/files/pub/lib/alsa-lib-1.2.11.tar.bz2|autotools|--disable-python --disable-topology --disable-ucm"
  "libXau|1.0.11|https://xorg.freedesktop.org/archive/individual/lib/libXau-1.0.11.tar.xz|autotools|"
  "libXdmcp|1.1.5|https://xorg.freedesktop.org/archive/individual/lib/libXdmcp-1.1.5.tar.xz|autotools|"
  "libxcb|1.17.0|https://xorg.freedesktop.org/archive/individual/lib/libxcb-1.17.0.tar.xz|autotools|"
  "libX11|1.8.10|https://xorg.freedesktop.org/archive/individual/lib/libX11-1.8.10.tar.xz|autotools|"
  "libXext|1.3.6|https://xorg.freedesktop.org/archive/individual/lib/libXext-1.3.6.tar.xz|autotools|"
  "libXrender|0.9.11|https://xorg.freedesktop.org/archive/individual/lib/libXrender-0.9.11.tar.xz|autotools|"
  "libXfixes|6.0.1|https://xorg.freedesktop.org/archive/individual/lib/libXfixes-6.0.1.tar.xz|autotools|"
  "libXrandr|1.5.4|https://xorg.freedesktop.org/archive/individual/lib/libXrandr-1.5.4.tar.xz|autotools|"
  "libXxf86vm|1.1.6|https://xorg.freedesktop.org/archive/individual/lib/libXxf86vm-1.1.6.tar.xz|autotools|"
  "libXi|1.8.2|https://xorg.freedesktop.org/archive/individual/lib/libXi-1.8.2.tar.xz|autotools|"
  "libXcursor|1.2.3|https://xorg.freedesktop.org/archive/individual/lib/libXcursor-1.2.3.tar.xz|autotools|"
  # Last: what it needs is above it, so a run that builds T2 whole has it.
  "libXtst|1.2.5|https://xorg.freedesktop.org/archive/individual/lib/libXtst-1.2.5.tar.xz|autotools||xorgproto libX11 libXext libXi libXfixes libXau libXdmcp libxcb libXrender"
)

T3=(
  "wayland|1.23.1|https://gitlab.freedesktop.org/wayland/wayland/-/releases/1.23.1/downloads/wayland-1.23.1.tar.xz|meson|-Ddocumentation=false -Dtests=false|libxml2 expat"
  # 1.45: what mesa 25.0.7.2 and .3 were built against (build-wayland-protocols.sh).
  "wayland-protocols|1.45|https://gitlab.freedesktop.org/wayland/wayland-protocols/-/releases/1.45/downloads/wayland-protocols-1.45.tar.xz|meson|-Dtests=false"
  "libxkbcommon|1.7.0|https://xkbcommon.org/download/libxkbcommon-1.7.0.tar.xz|meson|-Denable-docs=false -Denable-wayland=false -Denable-xkbregistry=false"
)

# T4 — the graphics core. libglvnd first: it is the vendor-neutral dispatch
# layer, so it must exist before mesa is built as a *vendor* rather than as a
# libGL replacement. That is what lets the mesa and NVIDIA paths coexist later.
T4=(
  # elfutils, for its libelf alone: radeonsi links it to read the ELF that
  # LLVM's AMDGPU backend emits for a shader. `--disable-debuginfod` and
  # `--without-*` keep the rest of elfutils — the debuginfo tooling — out of a
  # payload that exists to satisfy one dependency.
  "elfutils|0.191|https://sourceware.org/elfutils/ftp/0.191/elfutils-0.191.tar.bz2|autotools|--disable-debuginfod --disable-libdebuginfod --without-bzlib --without-lzma --without-zstd --disable-nls --program-prefix=eu- CFLAGS=-Wno-error"
  # glslang: mesa's Vulkan drivers compile built-in shaders at build time and
  # meson looks for `glslangValidator` by name. ENABLE_OPT=OFF keeps
  # SPIRV-Tools out of the picture — that optimiser is for glslang's own
  # command line, and mesa does not ask for it.
  "glslang|15.1.0|https://github.com/KhronosGroup/glslang/archive/refs/tags/15.1.0.tar.gz|cmake|-DENABLE_OPT=OFF -DGLSLANG_TESTS=OFF -DENABLE_CTEST=OFF"
  "libglvnd|1.7.0|https://gitlab.freedesktop.org/glvnd/libglvnd/-/archive/v1.7.0/libglvnd-v1.7.0.tar.gz|meson|-Dgles1=false -Dasm=enabled"
)

# ── T4b — the four packages that are NOT built by this file ─────────────
#
# Each has its own script because each needs something run_tier() cannot express.
# They are listed here so the build order is readable in one place.
#
#   llvm-dev           build-llvm-dev.sh           three cmake projects in
#                                                  sequence (llvm+clang, the
#                                                  SPIR-V translator, libclc),
#                                                  each consuming the last
#   spirv-tools        build-spirv-tools.sh        SPIRV-Headers at the revision
#                                                  SPIRV-Tools' own DEPS pins,
#                                                  then SPIRV-Tools; static only
#   directx-headers    build-directx-headers.sh    its whole Linux install is two
#                                                  static_library() calls, so meson
#                                                  buys nothing here
#   meson              build-meson.sh              pure Python; a repack, not a
#                                                  build (#562)
#   wayland-protocols  build-wayland-protocols.sh  data only; no compiler runs
#
# llvm-dev, spirv-tools and directx-headers are `status = "dev"`; wayland-protocols
# was already `stable` and stays that way.
#
# Both directx-headers and wayland-protocols were HOST INPUTS to the shipped mesa
# 25.0.7.1 -- but for two different reasons, and the second is the instructive one:
#
#   directx-headers    genuinely absent. Built once into /tmp and never packaged;
#                      that ad-hoc build's log shows
#                      `Found pkg-config: /usr/bin/pkg-config`.
#
#   wayland-protocols  ALREADY PACKAGED at 1.38 and published in both regions
#                      since 2026-08-05 -- and still unused. It was never
#                      installed in the home mesa was built in, and the T5 line
#                      below named it in neither `--deps` nor the extra pkgconfig
#                      path, so the host's copy answered instead.
#
# The second is the harder failure to see, because nothing is missing: the recipe
# is right, the payload is right, the runtime probe passes 7/7. Only the WIRING
# was absent, and an unwired build-time input is indistinguishable from a
# satisfied one unless somebody looks at what the build consumed.

# T5 — mesa. Everything above exists to make this line possible.
#
# gallium-drivers is the four hardware targets the design commits to:
# llvmpipe (CPU), iris (Intel), radeonsi (AMD), nouveau (NVIDIA-open), plus
# zink for Vulkan-on-GL. vulkan-drivers mirrors it.
#
# -Dglvnd=enabled is the load-bearing one: it makes mesa build as a libglvnd
# *vendor* (libGLX_mesa/libEGL_mesa) rather than as a libGL replacement, which
# is what lets the NVIDIA proprietary vendor sit alongside it in one subos.
#
# lmsensors is off — it only feeds a GPU temperature query, and enabling it
# would add another package to the tier list for a HUD readout.
#
# The staged-driver notes that used to sit here are gone because both stages
# happened: llvmpipe-only widened to five drivers, and vulkan-drivers went from
# empty to `amd` once glslang was packaged. iris and d3d12 are the last two, and
# each needed a package that did not exist:
#
#   iris   -> with_gallium_iris implies with_clc (meson.build:841), so
#             dependency('libclc') + LLVMSPIRVLib + clang-cpp  ->  llvm-dev
#   d3d12  -> dependency('DirectX-Headers') (meson.build:606)  ->  directx-headers
#
# ── THE DEPS FIELD, AND WHY IT WAS WRONG ────────────────────────────────
#
# This entry used to read `libxml2 expat`. That cannot be what built mesa:
# `--deps` is the ONLY mechanism that puts a package's .pc where pkg-config can
# see it, and measured 2026-08-08 no subos sysroot farm in this home -- including
# the one mesa was built in -- contains libglvnd.pc, libdrm.pc, x11.pc or any of
# the other twenty. Re-running this line as recorded stops at
#
#   meson.build:583:12: ERROR: Dependency "libglvnd" not found
#
# So the recorded command was not the command. The full list is spelled out now,
# because a build recipe that does not reproduce the build is worse than no
# recipe: it costs the next person the same afternoon and looks authoritative.
#
# libxml2 IS in the list, and my first version of this comment said it "was not
# needed" -- wrong, and wrong in the same way as the list it was correcting.
#
# mesa's own codegen does not use it (that is python now). `wayland-scanner` does:
# the wayland payload's bin/wayland-scanner has DT_NEEDED on libxml2.so.2 and
# libexpat.so.1, and pkgs/w/wayland.lua declared neither until this branch. So the
# dependency is real but it belongs to a BUILD TOOL from another package, which is
# why reading mesa's build files could not find it -- it surfaced 1957 targets in,
# with an error naming neither wayland nor mesa.
T5_x86_64=(
  "mesa|26.2.8|https://archive.mesa3d.org/mesa-26.2.8.tar.xz|meson|-Dgallium-drivers=llvmpipe,softpipe,radeonsi,nouveau,zink,iris,d3d12,virgl -Dvulkan-drivers=amd,intel -Dglvnd=enabled -Dplatforms=x11,wayland -Dllvm=enabled -Dshared-llvm=enabled -Dmesa-clc=enabled -Dgallium-d3d12-video=disabled -Dlmsensors=disabled -Dvalgrind=disabled -Dbuild-tests=false -Dgallium-extra-hud=false|llvm-dev spirv-tools wayland-protocols glslang libglvnd libdrm libX11 libxcb libXext libXfixes libXxf86vm libxshmfence wayland zlib expat elfutils xorgproto libpciaccess libXrandr libXau libXdmcp libXrender"
)

# 25.0.7.3 (virgl added) was built with the four build-only inputs in --deps as
# well: their bin/ goes on PATH, and mesa takes `llvm-config` from PATH -- the
# host's (LLVM 18) answered otherwise. Not with xim:libllvm installed in the
# subos: its libLLVM.so.20.1 (no SPIR-V target) is ahead of llvm-dev's on the
# build tools' RPATH, and mesa_clc fails on LLVMInitializeSPIRVTarget.
#
# The three build-only inputs mesa needs that are NOT --deps, because a
# `status = "dev"` package deliberately stages nothing into the sysroot:
#
#   XLINGS_GFX_PKGCONFIG_EXTRA=<llvm-dev>/lib/pkgconfig:<llvm-dev>/share/pkgconfig:<dxh>/share/pkgconfig:<wl-protocols>/share/pkgconfig
#
# BOTH llvm-dev directories, and that is not redundancy: libclc.pc is in
# share/pkgconfig and LLVMSPIRVLib.pc is in lib/pkgconfig. Naming only the first
# gets `libclc found: YES` followed by `Dependency "LLVMSPIRVLib" not found`,
# which reads like a broken package rather than a missing path.

# aarch64 (xlings design 2026-11-27 §5.8): the drivers a CPU and the GPUs an
# aarch64 machine takes through PCIe or virtio need. No iris (Intel's GPUs are
# on x86 alone) and no d3d12, so no clc chain: llvm-dev, spirv-tools and
# directx-headers are not inputs, mesa_clc is not built, and LLVM is libllvm
# itself (the L step below), staged whole into the SubOS for the build. The ARM
# SoC drivers (freedreno, panfrost, v3d, etnaviv, lima, asahi) wait for
# hardware to verify them on.
T5_aarch64=(
  "mesa|26.2.8|https://archive.mesa3d.org/mesa-26.2.8.tar.xz|meson|-Dgallium-drivers=llvmpipe,softpipe,virgl,zink,radeonsi,nouveau -Dvulkan-drivers=amd -Dglvnd=enabled -Dplatforms=x11,wayland -Dllvm=enabled -Dshared-llvm=enabled -Dlmsensors=disabled -Dvalgrind=disabled -Dbuild-tests=false -Dgallium-extra-hud=false|zlib"
)

# ── T6 — the GTK 4 stack ────────────────────────────────────────────────
#
# Entered only on the path of its own members: a target below it never
# reaches it, and mesa's closure does not need it (libepoxy, the one GL
# library gtk4 links, is T4). It replaces tools/res/graphics/
# build-gtk4-stack.sh; that script's order and options are kept, and the
# reasons next to each flag were moved with them. The design is
# .agents/docs/2026-12-09-graphics-gtk4-stack-closure-design.md §4.
#
# The base group is BUILT here rather than taken from the index, on both
# architectures: the x86_64 payloads of those packages exist, but a T6 target
# must compile against the same inputs on both architectures, staged by the
# same run. What it needs from the index is zlib (a gfx_tools package) and
# nothing else -- freetype and fontconfig come from T0, which therefore runs
# on x86_64 for a T6 target (see run_t0 below).
#
# Order inside the tier is the dependency order: pcre2 before libselinux
# (libselinux.so.1's DT_NEEDED), util-linux and libselinux before glib
# (-Dlibmount, -Dselinux), libjpeg-turbo before libtiff, cairo and the text
# libraries before pango, pango before gtk4.
#
# `deps` names the packages an entry needs that this run does NOT build.
# Everything else is staged by an entry above it, and run_tier drops a dep
# this run built -- the reason build-gtk4-stack.sh forbade a rebuilt package
# in the field at all: --deps means "installed from the index", so a package
# being rebuilt there would resolve to its OLD payload.
#
# The one repack: libjpeg-turbo. Upstream publishes an official signed .deb
# with the same sonames, so it is repacked rather than recompiled (see
# repack-upstream-deb.sh); its fifth field is the .deb's prefix to strip, not
# an option, and @DEB_ARCH@ is replaced with the .deb's architecture name.
#
# Options follow the recipe: a recipe's deps are the payload's contract, so
# what they declare is enabled and what they do not is disabled, with the
# measured failures recorded where they happened.
T6=(
  # ── base: no index dependency beyond glibc ───────────────────────────
  # pcre2: glib's regexps. The 8-bit library alone, no pcre2grep/pcre2test
  # (the payload carries neither the tools nor pcre2-config).
  "pcre2|10.42|https://github.com/PCRE2Project/pcre2/releases/download/pcre2-10.42/pcre2-10.42.tar.gz|autotools|--disable-static|"
  # pixman: cairo's rasteriser. Tests, the GTK demo, gnuplot output and
  # OpenMP are all outside the payload.
  "pixman|0.42.2|https://gitlab.freedesktop.org/pixman/pixman/-/archive/pixman-0.42.2/pixman-pixman-0.42.2.tar.gz|meson|-Dtests=disabled -Dgtk=disabled -Dgnuplot=false -Dopenmp=disabled -Dlibpng=disabled|"
  # libpng: cairo and gdk-pixbuf take it through zlib alone.
  "libpng|1.6.43|https://download.sourceforge.net/libpng/libpng-1.6.43.tar.xz|autotools|--disable-static|zlib"
  "libXinerama|1.1.5|https://xorg.freedesktop.org/archive/individual/lib/libXinerama-1.1.5.tar.xz|autotools|--disable-static|xorgproto libX11 libXext libxcb libXau libXdmcp"
  "libXdamage|1.1.7|https://www.x.org/releases/individual/lib/libXdamage-1.1.7.tar.xz|autotools|--disable-static|xorgproto libX11 libXfixes libxcb libXau libXdmcp"
  # libXft: pango's published .pc names `xft >= 2.0.0` in Requires.private
  # and nothing in this index provides it, so `pkg-config --cflags pango`
  # fails and gtk4 cannot configure.
  "libXft|2.3.9|https://www.x.org/releases/individual/lib/libXft-2.3.9.tar.xz|autotools|--disable-static|xorgproto libX11 libXrender freetype fontconfig libxcb libXau libXdmcp expat"
  "fribidi|1.0.13|https://github.com/fribidi/fribidi/releases/download/v1.0.13/fribidi-1.0.13.tar.xz|meson|-Ddocs=false -Dbin=false -Dtests=false|"
  # graphite2: the test, doc and gr2fonttest subdirectories are dropped by
  # patches/graphite2-1.3.14-no-tests.patch -- they do not compile against
  # GCC 13+, and nothing here ships them.
  "graphite2|1.3.14|https://github.com/silnrsi/graphite/releases/download/1.3.14/graphite2-1.3.14.tgz|cmake|-DCMAKE_POLICY_VERSION_MINIMUM=3.5|"
  "libdatrie|0.2.14|https://github.com/tlwg/libdatrie/releases/download/v0.2.14/libdatrie-0.2.14.tar.xz|autotools|--disable-static|"
  # libthai is not decoration: pango's libpango-1.0.so.0 has libthai.so.0 in
  # its DT_NEEDED and nothing in this index provides it.
  "libthai|0.1.30|https://github.com/tlwg/libthai/releases/download/v0.1.30/libthai-0.1.30.tar.xz|autotools|--disable-static|"
  # lib-only: the h2load suite drags in libev/openssl/jansson for no
  # consumer in this index.
  "nghttp2|1.70.0|https://github.com/nghttp2/nghttp2/releases/download/v1.70.0/nghttp2-1.70.0.tar.xz|autotools|--enable-lib-only --disable-static|"
  # runtime=no drops the libidn2/libunistring chain; the built-in PSL data
  # and every ASCII-domain query libsoup makes do not.
  "libpsl|0.23.3|https://github.com/rockdaboot/libpsl/releases/download/0.23.3/libpsl-0.23.3.tar.gz|meson|-Druntime=no -Dbuiltin=true -Dtests=false|"
  # Upstream's sqlite-tools-linux-x64 has four CLIs and no libsqlite3.so --
  # which is the half libsoup links.
  "sqlite|3.53.4|https://sqlite.org/2026/sqlite-autoconf-3530400.tar.gz|autotools|--disable-static --disable-readline|"
  # The repack (upstream's .deb): field 5 is the prefix inside it to strip.
  "libjpeg-turbo|3.2.0|https://github.com/libjpeg-turbo/libjpeg-turbo/releases/download/3.2.0/libjpeg-turbo-official_3.2.0_@DEB_ARCH@.deb|repack|opt/libjpeg-turbo"

  # ── system: glib's libmount and selinux halves ───────────────────────
  # Only the three libraries and their .pc files: bin/ and sbin/ stay empty
  # in the x86_64 payload, and no program here is a build input.
  "util-linux|2.40.2|https://mirrors.edge.kernel.org/pub/linux/utils/util-linux/v2.40/util-linux-2.40.2.tar.xz|autotools|--disable-all-programs --enable-libblkid --enable-libmount --enable-libuuid --disable-static --disable-nls|"
  # libselinux's Makefile is its own build system (`selinux` below: no
  # configure). Its payload needs libpcre2-8 and libc, and nothing else:
  # libsepol is used only by audit2why.c, which the library's source list
  # excludes, and upstream's .pc still names it in Requires.private from
  # when it was loadable -- so the .pc is edited, not just installed.
  "libselinux|3.11|https://github.com/SELinuxProject/selinux/releases/download/3.11/libselinux-3.11.tar.gz|selinux||"

  # ── glib ─────────────────────────────────────────────────────────────
  # The complete glib: its own bin/, every .pc and the gio-unix headers. The
  # published 2.80.0 payload is a partial extraction of a Debian build (no
  # gmodule-no-export-2.0.pc, no bin/, no include/gio-unix-2.0), and
  # glib.lua carries recipe-side repairs for it; this is the fix.
  #
  # -Dgio_module_dir=/nonexistent/xlings-gio-modules: GIO otherwise compiles
  # /usr/lib/gio/modules into libgio-2.0.so.0, which scans 32-bit host
  # modules on Fedora/RHEL or host 64-bit modules on Arch.
  "glib|2.88.3|https://download.gnome.org/sources/glib/2.88/glib-2.88.3.tar.xz|meson|-Dtests=false -Dintrospection=disabled -Dman-pages=disabled -Ddocumentation=false -Dnls=disabled -Dsysprof=disabled -Dlibmount=enabled -Dselinux=enabled -Dgio_module_dir=/nonexistent/xlings-gio-modules|libffi pcre2 zlib util-linux libselinux"

  # ── after glib ───────────────────────────────────────────────────────
  "graphene|1.10.8|https://github.com/ebassi/graphene/archive/refs/tags/1.10.8.tar.gz|meson|-Dtests=false -Dinstalled_tests=false -Dgtk_doc=false -Dintrospection=disabled|"
  # GTK 4 takes harfbuzz-subset as a HARD dependency and pango's
  # pangoft2.pc names harfbuzz-gobject in Requires.private; the published
  # 8.3.0 payload has one library and one .pc where upstream ships four.
  "harfbuzz|14.4.0|https://github.com/harfbuzz/harfbuzz/releases/download/14.4.0/harfbuzz-14.4.0.tar.xz|meson|-Dglib=enabled -Dgobject=enabled -Dfreetype=enabled -Dcairo=disabled -Dicu=disabled -Dtests=disabled -Ddocs=disabled -Dintrospection=disabled -Dutilities=disabled|pcre2 libffi zlib util-linux libselinux freetype"
  # cairo is REBUILT because GTK 4 hard-requires `cairo-gobject` and the
  # published payload has libcairo.so alone -- no libcairo-gobject.so, no
  # cairo-gobject.pc. There is no way to configure gtk4 against it.
  "cairo|1.18.4|https://gitlab.freedesktop.org/cairo/cairo/-/archive/1.18.4/cairo-1.18.4.tar.gz|meson|-Dtests=disabled -Dgtk_doc=false -Dglib=enabled -Dxlib=enabled -Dxcb=enabled -Dfreetype=enabled -Dfontconfig=enabled -Dpng=enabled -Dzlib=enabled|libpng zlib pixman freetype fontconfig expat libX11 libXext libXrender libxcb libXau libXdmcp xorgproto"
  # GTK 4 loads TIFF textures itself (`dependency('libtiff-4', 'tiff')`,
  # meson.build:418, no `required: false`). --disable-cxx drops libtiffxx
  # and with it libstdc++/libgcc_s, which the closure check would report as
  # unresolvable behind our loader.
  "libtiff|4.7.2|https://download.osgeo.org/libtiff/tiff-4.7.2.tar.gz|autotools|--disable-static --disable-cxx --disable-webp --disable-lzma --disable-zstd --disable-jbig --disable-lerc --disable-libdeflate|zlib"

  # ── pango ────────────────────────────────────────────────────────────
  # The features its recipe's deps declare: cairo, freetype, fontconfig,
  # harfbuzz (through pangoft2's Requires.private), fribidi, thai, xft.
  # pangoft2 is the one gtk4 requires whenever the x11 or wayland backend is
  # on (gtk4 meson.build:406).
  "pango|1.52.1|https://download.gnome.org/sources/pango/1.52/pango-1.52.1.tar.xz|meson|-Dgtk_doc=false -Dintrospection=disabled -Dinstall-tests=false -Dxft=enabled -Dfontconfig=enabled -Dfreetype=enabled -Dlibthai=enabled|"

  # ── application ──────────────────────────────────────────────────────
  # builtin_loaders=all links every loader INTO libgdk_pixbuf: no loader
  # modules, no loaders.cache with build-host paths baked into it.
  # glycin=disabled is not optional: 2.44 wraps it in
  # enable_auto_if(linux), so on Linux `auto` means REQUIRED, and it would
  # also disable the png/jpeg loaders (png_opt is disable_auto_if(glycin)).
  "gdk-pixbuf|2.44.8|https://download.gnome.org/sources/gdk-pixbuf/2.44/gdk-pixbuf-2.44.8.tar.xz|meson|-Dglycin=disabled -Dbuiltin_loaders=all -Dtiff=enabled -Dintrospection=disabled -Dman=false -Dtests=false -Dinstalled_tests=false -Ddocumentation=false -Dgio_sniffing=false|pcre2 libffi zlib util-linux libselinux libpng"
  # tls_check=false is the build-time face of the HTTPS limitation recorded
  # in libsoup.lua: glib-networking is not in this index, and TLS in libsoup
  # is a RUNTIME GIO module either way, so HTTP works and HTTPS reports
  # "TLS support is not available" until that chain lands.
  "libsoup|3.6.6|https://download.gnome.org/sources/libsoup/3.6/libsoup-3.6.6.tar.xz|meson|-Dtls_check=false -Dgssapi=disabled -Dntlm=disabled -Dbrotli=disabled -Dintrospection=disabled -Dvapi=disabled -Ddocs=disabled -Dtests=false -Dsysprof=disabled -Dpkcs11_tests=disabled -Dautobahn=disabled|pcre2 libffi zlib util-linux libselinux"
  "libepoxy|1.5.10|https://github.com/anholt/libepoxy/archive/refs/tags/1.5.10.tar.gz|meson|-Dtests=false -Ddocs=false -Dglx=yes -Degl=yes -Dx11=true|libglvnd libX11 xorgproto"
  # vulkan-headers first: vulkan-loader's configure is
  # find_package(VulkanHeaders CONFIG QUIET), and on aarch64 the index has no
  # vulkan-headers payload to install. Its CMake config lands in
  # share/cmake/VulkanHeaders, which CMAKE_PREFIX_PATH (the subos) finds.
  "vulkan-headers|1.4.313|https://github.com/KhronosGroup/Vulkan-Headers/archive/refs/tags/v1.4.313.tar.gz|cmake|-DVULKAN_HEADERS_ENABLE_TESTS=OFF|"
  # DirectFB is not in this index; the wayland/xcb/xlib WSI stays on.
  "vulkan-loader|1.4.313|https://github.com/KhronosGroup/Vulkan-Loader/archive/refs/tags/v1.4.313.tar.gz|cmake|-DBUILD_TESTS=OFF -DBUILD_WERROR=OFF -DBUILD_WSI_DIRECTFB_SUPPORT=OFF|vulkan-headers wayland libX11 libxcb xorgproto"

  # ── gtk4 ─────────────────────────────────────────────────────────────
  # x11 and wayland backends both on; vulkan and the media/print backends
  # off (no gstreamer, no cups in the index). build-tests/demos off: they add
  # nothing to a payload and pull extra dependencies. The two patches under
  # patches/ apply by convention (gtk4-4.16.13-*).
  "gtk4|4.16.13|https://download.gnome.org/sources/gtk/4.16/gtk-4.16.13.tar.xz|meson|-Dx11-backend=true -Dwayland-backend=true -Dbroadway-backend=false -Dvulkan=disabled -Dmedia-gstreamer=disabled -Dprint-cups=disabled -Dbuild-tests=false -Dbuild-demos=false -Dbuild-examples=false -Dbuild-testsuite=false -Dintrospection=disabled -Ddocumentation=false -Dman-pages=false -Dcloudproviders=disabled -Dsysprof=disabled -Dtracker=disabled -Dcolord=disabled|pcre2 libffi zlib util-linux libselinux pango freetype fontconfig fribidi libpng libdrm libX11 libXext libXi libXcursor libXfixes libXrandr libXinerama libXrender libxcb libXau libXdmcp xorgproto libxkbcommon wayland wayland-protocols libglvnd"
)

TO="" SKIP="" BUILT=" " DONE=0

run_tier() {  # <tier-name> <entries...>
    local tier="$1"; shift
    local entry name version url system extra deps d
    for entry in "$@"; do
        [[ $DONE -eq 1 ]] && return 0
        # The sixth field is optional: xlings packages whose payload is a build
        # dependency but which do not stage themselves into the subos sysroot.
        # See build-in-subos.sh --deps.
        IFS='|' read -r name version url system extra deps <<<"$entry"
        [[ " $SKIP " == *" $name "* ]] && continue
        echo "── $tier :: $name $version ──────────────────────────────"
        local args=(--name "$name" --version "$version" --url "$url"
                    --system "$system")
        # A dependency this run built is staged into the subos already;
        # --deps names what xlings installed.
        local kept=""
        for d in ${deps:-}; do [[ "$BUILT" == *" $d "* ]] || kept="$kept $d"; done
        [[ -n "$kept" ]] && args+=(--deps "${kept# }")
        # A repack is not a build: upstream's published .deb is rewritten to
        # this index's payload shape by its own script, which stages it the
        # same way. The fifth field is the prefix inside the archive to strip,
        # and @DEB_ARCH@ in the URL is the .deb's name for this architecture.
        if [[ "$system" == repack ]]; then
            local darch
            case "$ARCH" in
                x86_64)  darch=amd64 ;;
                aarch64) darch=arm64 ;;
                *) echo "tiers.sh: no .deb architecture name for $ARCH" >&2; return 3 ;;
            esac
            bash "$REPACK" --name "$name" --version "$version" \
                --url "${url//@DEB_ARCH@/$darch}" --strip-prefix "$extra" \
                --arch "$ARCH" || return $?
            BUILT="$BUILT$name "
            [[ "$name" == "$TO" ]] && DONE=1
            continue
        fi
        # `|| return $?`, not `|| return 1`: this is a pass-through, and
        # rewriting the child's status to 1 erases the difference between "the
        # build broke" and "this machine could not start it" (exit 3, see
        # .agents/tools/README.md). The tier still stops either way.
        # shellcheck disable=SC2086
        if [[ -n "$extra" ]]; then
            bash "$BUILD" "${args[@]}" -- $extra || return $?
        else
            bash "$BUILD" "${args[@]}" || return $?
        fi
        BUILT="$BUILT$name "
        [[ "$name" == "$TO" ]] && DONE=1
    done
    return 0
}

# L -- libllvm, built and staged whole (headers, llvm-config) for mesa.
run_llvm() {
    [[ $DONE -eq 1 || " $SKIP " == *" libllvm "* ]] && return 0
    echo "── L :: libllvm 20.1.7 ──────────────────────────────"
    bash "$HERE/build-libllvm.sh" 20.1.7 || return $?
    BUILT="${BUILT}libllvm "
    [[ "$TO" == libllvm ]] && DONE=1
    return 0
}

WHICH="${1:-all}"; shift || true
while [[ $# -gt 0 ]]; do
  case "$1" in
    --to)   TO="$2"; shift 2 ;;
    --skip) SKIP="$2"; shift 2 ;;
    *)      echo "usage: $0 [TH|T0|T1|T2|T3|T4|T5|T6|all] [--to <name>] [--skip '<names>']" >&2; exit 2 ;;
  esac
done
T5_name="T5_$ARCH[@]"; T5=("${!T5_name}")

# Is the target a T6 member? A T6 target builds nothing above it: mesa (T5)
# and libllvm are not in its closure, and building them would double the job.
# The other direction needs no flag: run_tier returns once $TO is built, and
# $TO in T5 or below is always reached before T6 is entered.
IN_T6=0
if [[ -n "$TO" ]]; then
  for entry in "${T6[@]}"; do
    [[ "${entry%%|*}" == "$TO" ]] && IN_T6=1
  done
fi

# T0's freetype and fontconfig: pango and gtk4 draw text through them, so a
# T6 target builds them in-run on BOTH architectures -- the same inputs on
# each, and nothing installed from the index beforehand. mesa does not need
# them, and building them for a mesa target would only lengthen the job.
run_t0() {
  if [[ -n "$TO" && $IN_T6 -eq 0 ]]; then
    local saved="$SKIP"; SKIP="$SKIP freetype fontconfig"
    run_tier T0 "${T0[@]}"; local rc=$?; SKIP="$saved"; return $rc
  fi
  run_tier T0 "${T0[@]}"
}
# libllvm: mesa's LLVM on aarch64, and nothing else's. A T6 target is not
# built against it (libglvnd is not mesa), so the hours stay out of its job.
maybe_llvm() { [[ "$ARCH" == x86_64 || $IN_T6 -eq 1 ]] || run_llvm; }
# T4b for mesa x86_64: directx-headers is the d3d12 driver's build input, and
# meson's wrap would fetch it mid-build -- the host-input class this factory
# refuses. Built here so the dependency is named and versioned; its .pc goes in
# through the pkgconfig hook, because --deps cannot reach a status=dev package.
maybe_t4b() {
    [[ "$TO" == mesa && "$ARCH" == x86_64 ]] || return 0
    # res.sh exports the work tree; without it this is not a factory run (the
    # order tests drive this file with fakes and no work tree).
    local w="${XLINGS_GFX_WORK:-}"
    if [[ -z "$w" ]]; then
        echo "[tiers] T4b skipped: XLINGS_GFX_WORK is unset" >&2
        return 0
    fi
    # The script travels with this one: res.sh copies tools/res/graphics to
    # /w/graphics, and the container's work tree is /w/gfx. Measured: the first
    # attempt asked for /w/gfx/graphics/build-directx-headers.sh.
    bash "$HERE/build-directx-headers.sh" 1.721.2 || return $?
    XLINGS_GFX_PKGCONFIG_EXTRA="$w/dist/directx-headers-1.721.2/share/pkgconfig"
    export XLINGS_GFX_PKGCONFIG_EXTRA
}

# mesa: only when the target is not a T6 member. With `all` and no --to both
# run; with --to in T5 run_tier T5 sets DONE and T6 returns at its first entry.
maybe_t5() { [[ $IN_T6 -eq 1 ]] || run_tier T5 "${T5[@]}"; }
maybe_t6() {
  [[ $IN_T6 -eq 1 || -z "$TO" ]] || return 0
  run_tier T6 "${T6[@]}"
}

case "$WHICH" in
  TH)  run_tier TH "${TH[@]}" ;;
  T0)  run_tier T0 "${T0[@]}" ;;
  T1)  run_tier T1 "${T1[@]}" ;;
  T2)  run_tier T2 "${T2[@]}" ;;
  T3)  run_tier T3 "${T3[@]}" ;;
  T4)  run_tier T4 "${T4[@]}" ;;
  T5)  run_tier T5 "${T5[@]}" ;;
  T6)  run_tier T6 "${T6[@]}" ;;
  # T0 runs here for T6 targets on x86_64 too (run_t0), and T3 too: mesa's
  # wayland platform is built against it.
  all)
      # What no res target has in its closure: the JDK's sound library and
      # `file` (a TH package nothing runs). libXi, libXcursor and libxkbcommon
      # ARE in a T6 target's closure -- gtk4 links all three -- and are
      # skipped only when nothing needs them. elfutils and glslang are mesa's
      # shader toolchain, and a T6 target does not build mesa.
      # `file` is skipped because no build RUNS it -- unless it is the target.
      # No `local` here: this branch of the case is the top level of the
      # script, where `local` is an error that `bash -n` does not catch.
      if [[ $IN_T6 -eq 1 ]]; then
        skip_list="alsa-lib libXtst file elfutils glslang"
      else
        skip_list="alsa-lib libXi libXcursor libXtst libxkbcommon file"
      fi
      # The target is never skipped: these five are T3 members and also the
      # T6-only additions of gtk4's x11 closure, so `--to libXi` used to skip
      # libXi itself and then exit "in no tier run".
      for s in $skip_list; do
        [[ "$s" == "$TO" ]] || SKIP="$SKIP $s"
      done
      run_tier TH "${TH[@]}" \
         && run_t0 \
         && run_tier T1 "${T1[@]}" && run_tier T2 "${T2[@]}" \
         && run_tier T3 "${T3[@]}" && run_tier T4 "${T4[@]}" \
         && maybe_llvm && maybe_t4b && maybe_t5 && maybe_t6 ;;
  *)   echo "usage: $0 [TH|T0|T1|T2|T3|T4|T5|T6|all] [--to <name>] [--skip '<names>']" >&2; exit 2 ;;
esac
status=$?
[[ $status -ne 0 || -z "$TO" || $DONE -eq 1 ]] || { echo "tiers.sh: $TO is in no tier run for $ARCH" >&2; exit 2; }
exit $status
