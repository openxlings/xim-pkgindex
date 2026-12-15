# shellcheck shell=bash
# The graphics stack -- mesa and its closure (xlings design 2026-11-27 §5.8) --
# as res-build resources: sourced by tools/res/build.sh, whose helpers it uses
# (debian, source_of, input, seal, log, die; $what $version $out $work $arch
# $here).
#
# The build is this directory's: tiers.sh's order, build-in-subos.sh's build
# and its two checks (no input from the host, no host path in the payload),
# build-libllvm.sh for LLVM. They build in a SubOS, never on the machine
# around it: a released xlings makes the SubOS inside the pinned Debian
# container and installs the index's toolchain for this architecture into it.
# What the container itself gives a build is programs (sh, sed, pkg-config,
# bison), which leave nothing in a payload; build-in-subos.sh's input check
# fails a build that was configured against anything outside the home.
#
# A package is built in one SubOS with everything tiers.sh puts before it
# (minutes for the X libraries; mesa also builds LLVM), so a job needs no
# other job's artifact, and what it publishes is what it built.
#
# Then, as every res-build product: it is of this machine (rule M's static
# surface: the ELF files directly in bin/, sbin/, lib/ and lib64/), it needs no
# symbol version the index's gcc-runtime lacks (the libraries a consumer is
# given at run time are gcc-runtime 15.1.0's), it carries its provenance, and
# it is named <name>-<version>-linux-<arch>.tar.gz under the top directory the
# x86_64 payload of the same version has, which the recipe's install() moves.

# The client that makes the SubOS, and what it installs there.
gfx_client=2026.11.23.1
gfx_tools="glibc@2.44.3 gcc@16.2.0 gcc-runtime@15.1.0 binutils@2.47 ninja@1.12.1 python@3.13.12 patchelf@0.18.0 make@4.3 zlib@1.3.1 libxml2@2.13.5-1 perl@5.44.0"
# mesa's build-only inputs are `status = "dev"` packages: they stage nothing
# into the sysroot, so build-in-subos.sh reaches them through its explicit
# pkgconfig hook instead of --deps (see the hook's comment). The payload
# directories are the ones xlings just installed.
gfx_extra_tools=""
gfx_extra_pc_deps=""
# ...on x86_64 only. aarch64's mesa has no d3d12, so no clc chain (design
# §5.8); installing the group there is not harmless: the published
# spirv-tools payload is x86_64, its SPIRV-Tools.pc is picked up by meson, and
# libgallium links that archive -- measured on the aarch64 runner as
# "Relocations in generic ELF (EM: 62) ... file in wrong format".
gfx_switch_gcc=""
if [[ "$what" == mesa && "$arch" == x86_64 ]]; then
    # directx-headers builds two C++ archives that get linked into libgallium;
    # with g++ 16 their libstdc++ floor rises above gcc-runtime@15.1.0 (the
    # runtime a consumer gets), so that script refuses (measured: "subos g++
    # is 16.2.0"). The T4b and mesa steps of this one job run on 15.1.0, the
    # version gcc-runtime ships.
    gfx_extra_tools="llvm-dev@20.1.7.1 spirv-tools@2025.1 wayland-protocols@1.45 gcc@15.1.0"
    gfx_switch_gcc="&& /w/xh/bin/xlings use gcc 15.1.0 </dev/null >>/w/logs/tools.log 2>&1"
    # build-in-subos.sh resolves each to its payload and adds lib/ and
    # share/pkgconfig; a status=dev package stages nothing into the sysroot.
    gfx_extra_pc_deps="llvm-dev spirv-tools wayland-protocols"
fi
# The upstream version tiers.sh builds, for the version the index publishes:
# mesa 25.0.7.3 is the index's third build of 25.0.7; <version>-r<N> is the
# Nth rebuild of an asset already published (a published asset is never
# replaced), under the same payload directory.
src_version="${version%-r[0-9]*}"
case "$what" in
    # 25.0.7.3 is the index's third build of 25.0.7; 26.2.8 is the source's own
    # three-part version and stripping a part would name 26.2.
    mesa) [[ "$src_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] && src_version="${src_version%.*}" ;;
esac

# llvm-dev and the 22/23 libllvm family build LLVM from source, so they need
# mesa's compiler: gcc 15.1.0 on x86_64 (16.x ICEs on AMDGPUAsmParser.cpp, and
# 15.1.0 is the runtime a consumer is given). aarch64 has no gcc 15 in the
# index; its oldest is 16.2.0 (the same compiler libllvm 20.1.7 uses there).
# libllvm 20.x is the frozen mesa library and keeps its own script and compiler.
gfx_family_llvm=0
if [[ "$what" == llvm-dev ]]; then
    gfx_family_llvm=1
elif [[ "$what" == libllvm && "$src_version" != 20.* ]]; then
    gfx_family_llvm=1
fi
if [[ "$gfx_family_llvm" == 1 && "$arch" == x86_64 ]]; then
    gfx_extra_tools="gcc@15.1.0"
    gfx_switch_gcc="&& /w/xh/bin/xlings use gcc 15.1.0 </dev/null >>/w/logs/tools.log 2>&1"
fi
# cmake: Kitware's release for this architecture (inputs.txt), until the
# index's cmake entry for it is published.
gfx_cmake=4.5.1

cp -r "$here/graphics" "$work/graphics"
cp "$here/inputs.txt" "$work/inputs.txt"
xl="xlings-$gfx_client-linux-$arch.tar.gz"
curl -fsSL --retry 3 -o "$work/$xl" "https://github.com/openxlings/xlings/releases/download/v$gfx_client/$xl"
curl -fsSL --retry 3 -o "$work/$xl.sha256" "https://github.com/openxlings/xlings/releases/download/v$gfx_client/$xl.sha256"
(cd "$work" && sha256sum -c "$xl.sha256" >/dev/null) || die "the xlings client does not match its digest"
source_of "cmake-linux-$arch" "$gfx_cmake" \
    "https://github.com/Kitware/CMake/releases/download/v$gfx_cmake/cmake-$gfx_cmake-linux-$arch.tar.gz" "$work/cmake.tar.gz"

if [[ "$gfx_family_llvm" == 1 ]]; then
    # One source build produces both llvm-dev and libllvm of this version; the
    # factory takes the requested one out of dist/ (build-llvm-family.sh's
    # names are already <what>-<version>-linux-<arch>.tar.gz).
    gfx_step="bash /w/graphics/build-llvm-family.sh $src_version"
elif [[ "$what" == libllvm ]]; then
    # 20.x: the frozen mesa library (build-libllvm.sh, LLVM targets X86;AMDGPU).
    gfx_step="XLINGS_GFX_STAGE=0 bash /w/graphics/build-libllvm.sh $src_version"
else
    # What the run skips is tiers.sh's answer, not this file's: only it knows
    # which tier the target is in (a T6 target needs libXi, libXcursor and
    # libxkbcommon; mesa does not, and needs no T6 at all).
    gfx_step="bash /w/graphics/tiers.sh all --to $what"
fi
log "graphics: $what $src_version in a SubOS of xlings $gfx_client ($gfx_tools)"
# The container's programs: the bootstrap set. It fetches and unpacks the
# client and cmake, and that is all it is for. What a build runs is tiers.sh
# TH, built from upstream's release, so no version of it is Debian's to
# change. build.sh records this set in README.provenance.
gfx_prep="apt-get -qq update && apt-get install -y --no-install-recommends ca-certificates curl xz-utils >/dev/null"  # host-dep-ok: the pinned build container's recipe
debian "$gfx_prep \
    && mkdir -p /w/xl /w/logs && tar -xzf /w/$xl -C /w/xl && export XLINGS_HOME=/w/xh XLINGS_NON_INTERACTIVE=1 \
    && (cd /w/xl/*/ && ./bin/xlings self install) </dev/null >/w/logs/xlings-install.log 2>&1 \
    && /w/xh/bin/xlings install -y $gfx_tools $gfx_extra_tools </dev/null >/w/logs/tools.log 2>&1 $gfx_switch_gcc \
    && mkdir -p /w/cmake && tar -xzf /w/cmake.tar.gz -C /w/cmake --strip-components=1 \
    && export PATH=/w/xh/subos/default/bin:/w/cmake/bin:\$PATH XLINGS_GFX_SUBOS=default XLINGS_GFX_WORK=/w/gfx XLINGS_GFX_INPUTS=/w/inputs.txt XLINGS_GFX_PKGCONFIG_DEPS='$gfx_extra_pc_deps' \
    && gcc --version | head -1 && cmake --version | head -1 \
    && $gfx_step" \
  || { for f in "$work"/logs/*.log $(ls -t "$work"/gfx/*.log 2>/dev/null | head -2); do
           [[ -f "$f" ]] && { log "--- ${f#"$work"/}"; tail -40 "$f" >&2; }; done
       mkdir -p "$out/failed-$what" && cp "$work"/logs/*.log "$work"/gfx/*.log "$out/failed-$what/" 2>/dev/null || true
       die "$what $src_version: the build failed"; }

built="$work/gfx/dist/$what-$src_version-linux-$arch.tar.gz"
[[ -f "$built" ]] || die "no $built"
mkdir -p "$work/pay" && tar -xzf "$built" -C "$work/pay"
d="$(ls "$work/pay")"
[[ "$d" == "$what-$src_version" ]] || die "the payload's directory is $d, not $what-$src_version"
# fontconfig's install() moves the directory named as the asset is.
if [[ "$what" == fontconfig ]]; then
    mv "$work/pay/$d" "$work/pay/$what-$version-linux-$arch"; d="$what-$version-linux-$arch"
fi

# Rule M on the static surface, as the client judges an asset before it is
# registered (xlings docs/specs/payload-rules.md).
case "$arch" in x86_64) want=62 ;; aarch64) want=183 ;; esac
n=0
for f in "$work/pay/$d"/{bin,sbin,lib,lib64}/*; do
    [[ -f "$f" && ! -L "$f" && "$(head -c4 "$f")" == $'\x7fELF' ]] || continue
    m="$(od -An -t u2 -j 18 -N 2 "$f" | tr -d ' ')"
    [[ "$m" == "$want" ]] || die "${f#"$work/pay/"} is for ELF machine $m, not $arch"
    n=$((n + 1))
done
log "rule M: $n ELF files on the surface, all $arch"

# What it asks of the C++ runtime and of libgcc, against gcc-runtime 15.1.0.
rt="$(find "$work/xh/data/xpkgs" -path '*gcc-runtime/15.1.0/*' -name 'libstdc++.so.6' 2>/dev/null | head -1 || true)"
rt="${rt%/*}"
[[ -f "$rt/libstdc++.so.6" && -f "$rt/libgcc_s.so.1" ]] \
    || die "no gcc-runtime 15.1.0 in the SubOS's home: $(ls "$work/xh/data/xpkgs" 2>&1 | tr '\n' ' ')"
have="$(readelf -V --wide "$rt/libstdc++.so.6" "$rt/libgcc_s.so.1" | sed -n '/Version definition/,/Version needs/p' \
        | grep -oE '(GLIBCXX|CXXABI|GCC)_[0-9.]+' | sort -u || true)"
need="$(find "$work/pay/$d" -type f -exec sh -c 'head -c4 "$1" | grep -q ELF && readelf -V --wide "$1"' _ {} \; \
        | sed -n '/Version needs/,$p' | grep -oE '(GLIBCXX|CXXABI|GCC)_[0-9.]+' | sort -u || true)"
missing="$(comm -13 <(echo "$have") <(echo "$need") | tr '\n' ' ')"
[[ -z "${missing// /}" ]] || die "needs $missing, which gcc-runtime 15.1.0 does not define"
glibc_max="$(find "$work/pay/$d" -type f -exec sh -c 'head -c4 "$1" | grep -q ELF && readelf -V --wide "$1"' _ {} \; \
        | grep -oE 'GLIBC_2\.[0-9]+' | sort -t. -k2 -n -u | tail -1 || true)"
log "runtime: every C++ and libgcc symbol version is gcc-runtime 15.1.0's; newest glibc one ${glibc_max:-none}"

if [[ "$what" == libjpeg-turbo ]]; then
    provenance "pay/$d" "$what $src_version for linux-$arch, repacked from upstream's official signed .deb (sha256 in xim-pkgindex tools/res/inputs.txt) by tools/res/graphics/repack-upstream-deb.sh, which moves the tree and proves every shipped ELF byte-identical to the .deb's; checked: rule M on its surface ($n files), no symbol version beyond gcc-runtime 15.1.0 (newest glibc: ${glibc_max:-none})"
else
    provenance "pay/$d" "$what $src_version for linux-$arch, built from upstream's source (sha256 in xim-pkgindex tools/res/inputs.txt) by tools/res/graphics (tiers.sh, build-in-subos.sh$([[ ( "$what" == libllvm && "$gfx_family_llvm" == 0 ) || "$what" == mesa ]] && echo ", build-libllvm.sh")$([[ "$gfx_family_llvm" == 1 ]] && echo ", build-llvm-family.sh")) in a SubOS that xlings $gfx_client made in Debian 12 with the index's $gfx_tools, the helpers of tiers.sh TH built from upstream's release ahead of it, and cmake $gfx_cmake (Kitware); checked: no input from outside the home, no host path in the payload, rule M on its surface ($n files), no symbol version beyond gcc-runtime 15.1.0 (newest glibc: ${glibc_max:-none})"
fi
# The payload is complete, provenance included, and this is the last point
# before it is sealed: a path of this machine in a shipped file is a build
# record that fails on the next machine, and build-in-subos.sh's scrub ran on
# its own payload only -- not on the README this step adds.
check_factory_paths "$work/pay/$d"
file="$out/$what-$version-linux-$arch.tar.gz"
tar --sort=name --owner=0 --group=0 --numeric-owner --mtime=@0 --format=gnu --hard-dereference -cf - -C "$work/pay" "$d" | gzip -n -9 > "$file"
python3 -c 'import sys, tarfile; sys.exit(any(m.islnk() for m in tarfile.open(sys.argv[1])))' "$file" || die "$file holds a hard link"
seal "$file"
