-- One coordinate, two uses: the declared build dependency below and the
-- lookups in install() and config(). They must agree on the version: a client
-- before libxpkg 0.0.76 answers a name-only lookup in config() with nothing
-- (the installer's build-dependency environment surrounds install() only), and
-- an exact coordinate resolves on every client (xim-pkgindex#2097; graphics.lua
-- does the same).
local PATCHELF = "xim:patchelf@0.18.0"
local PATCHELF_NAME, PATCHELF_VERSION = PATCHELF:match("^(.+)@([^@]+)$")

package = {
    spec = "2",

    homepage = "https://www.nvidia.com/en-us/drivers/",
    name = "nvidia-gl-host-link",
    description = "Sentinel: stable symlinks to the host's NVIDIA proprietary GL/EGL userspace",

    authors = {"xlings contributors"},
    -- The recipe. The libraries it links to are NVIDIA's and are neither
    -- copied nor redistributed by this package — see below.
    licenses = {"Apache-2.0"},
    repo = "https://github.com/openxlings/xim-pkgindex",

    type = "package",
    archs = {"x86_64"},
    status = "stable",
    categories = {"graphics", "gpu", "nvidia", "lib"},
    keywords = {"nvidia", "opengl", "egl", "glx", "host-link", "sentinel"},

    -- The host file the links are generated from (xpkg manifest v1 §3.2): the
    -- version of the NVIDIA kernel module now loaded. A client from xlings
    -- 2026.11.23.1 records it after config() and runs config() again where it
    -- reads differently (install, `xlings use`, SubOS entry, `self doctor`);
    -- config() links the driver's files as they are then (__link_host). An
    -- older client ignores the field, and `xlings-gl-doctor` still reports the
    -- mismatch.
    host_facts = {
        linux = { "/sys/module/nvidia/version" },
    },

    -- The self-check is a real program and has to be declared as one.
    --
    -- Measured: `xvm.add("xlings-gl-doctor", {...})` alone registers the node
    -- with the right kind, binding and filename -- and no shim appears in
    -- `<subos>/bin`. The declaration is what makes xlings materialise one, and it
    -- is also what the post-install check reads when it verifies that a package
    -- registered what it promised ("installed but registered none of the
    -- programs it declares"). Without it the node exists and nothing can run it.
    programs = {"xlings-gl-doctor"},
    xvm_enable = true,

    -- ─────────────────────────────────────────────────────────────────────
    -- The one userspace dependency the graphics stack keeps on the host.
    --
    -- Everything else in the stack is ours: mesa, libglvnd, the X11 client
    -- libraries, LLVM. This is the exception, and it is an exception for two
    -- reasons that no amount of packaging removes:
    --
    --   * The NVIDIA proprietary GL userspace is in lockstep with the kernel
    --     module. libGLX_nvidia 550.144.03 talks to nvidia.ko 550.144.03 and
    --     to nothing else. We do not own the kernel module, so we cannot own
    --     the userspace half either.
    --   * The NVIDIA driver EULA does not permit redistribution.
    --
    -- Design: xlings/.agents/docs/2026-08-05-graphics-stack-ecosystem-closure.md §6
    --
    -- WHAT THIS DOES
    --   Symlinks the host's NVIDIA userspace into <install_dir>/lib, and
    --   writes a glvnd vendor JSON pointing at that symlink.
    --
    -- WHAT IT DOES NOT DO
    --   Copy or redistribute any NVIDIA library. Every file it creates is a
    --   symlink to a file the host's own driver package installed.
    --
    -- WHY LINK THE WHOLE SET AND NOT JUST THE TWO VENDOR LIBRARIES
    --   libGLX_nvidia.so.0's DT_NEEDED reads, verbatim:
    --     libnvidia-glsi.so.550.144.03  libnvidia-tls.so.550.144.03
    --     libnvidia-glcore.so.550.144.03  libX11.so.6  libXext.so.6
    --   The private halves carry the driver version IN THE SONAME, so only a
    --   symlink of exactly that name resolves them. Linking the two vendor
    --   entry points alone produces a library that loads on the host (ld.so
    --   cache) and fails in a subos, which is the difference this package
    --   exists to erase. libX11/libXext are the two it needs from us, and
    --   they are declared as deps below.
    --
    -- WHEN THE HOST HAS NO NVIDIA DRIVER
    --   install() succeeds and links nothing. That is deliberate: this is a
    --   sentinel, and "no NVIDIA on this machine" is a normal state, not a
    --   failure. mesa's llvmpipe still renders, which is what glvnd falls
    --   back to when no NVIDIA vendor JSON is present.
    xpm = {
        linux = {
            -- What the host's vendor libraries link against and we supply:
            -- libX11/libXext by DT_NEEDED, glibc for libc/libpthread/libdl,
            -- and libglvnd because it is what dispatches to a vendor at all.
            -- install() links each of these into this package's own lib dir,
            -- so declaring them is not decoration — it is where they come
            -- from. glibc is pinned for the reason mesa's is; see that recipe.
            -- The SPLIT form, spelled out: `runtime = {...}, build = {...}`.
            --
            -- Not a positional list with `build` beside it. That mixed shape
            -- reads identically and every client before libxpkg 0.0.52 takes
            -- the legacy branch on it -- `build` is dropped and the runtime
            -- entries are copied into build_deps in its place. Nothing
            -- reports it; the install succeeds having done neither thing.
            -- The split form means the same thing on every client that has
            -- ever existed.
            deps = {
                runtime = {
                    "xim:libglvnd@>=1.7",
                    "xim:libX11@>=1.8",
                    "xim:libXext@>=1.3",
                    "xim:glibc@>=2.39",
                    -- The empty ELF object the interposer is built from.
                    -- There is no compiler at install time and patchelf edits
                    -- objects rather than creating them, so it is shipped
                    -- (AD-12).
                    "xim:interposer-stub@>=0.1",
                },
                -- patchelf is what BUILDS the interposer, not merely what
                -- tweaks an already-good object: without it there is no
                -- vendor entry point at all. libxpkg resolves it payload-
                -- first, but only if the payload is in this home's store;
                -- otherwise it falls back to the host's and says so.
                -- Declaring it is what makes the fallback unnecessary rather
                -- than merely reported.
                build = { PATCHELF },
            },
            exports = {
                runtime = { libdirs = { "lib" } },
            },
            ["latest"] = { ref = "0.1.4" },
            -- No payload: everything this package installs is a symlink it
            -- creates at install time from what it finds on the host. The
            -- version is the recipe's, not the driver's — the driver version
            -- is whatever the host has, and pinning it here would make the
            -- package wrong on every machine but one.
            --
            -- 0.1.1: install() now also writes `.host-driver-version` and
            -- `bin/xlings-gl-doctor`, so what this package PUTS ON DISK changed
            -- even though nothing is downloaded. A recipe whose output changed
            -- has to be a new version for the ordinary reason -- but here it is
            -- also load-bearing for CI, which is how the need surfaced:
            --
            --   `graphics` depends on `xim:nvidia-gl-host-link`, and in CI that
            --   prefix resolves to the PUBLISHED 0.1.0. So installing `graphics`
            --   first put published-0.1.0 on disk under that exact name@version,
            --   and the later `local:nvidia-gl-host-link@0.1.0` step found it
            --   already installed, skipped install() entirely, and failed the
            --   `programs` check with no doctor script and no diagnostic --
            --   not even the "no NVIDIA driver" warning, because the hook never
            --   ran. A distinct version makes local and published different
            --   packages again.
            --
            -- And 0.1.0 is GONE rather than kept alongside, which is safe
            -- exactly because there is no payload: an old version of this
            -- package cannot be reproduced anyway -- it links whatever the host
            -- has today, so "0.1.0" names a recipe, not an artifact anyone can
            -- get back. Nothing pins it (`graphics` asks for `>=0.1`), and an
            -- existing install keeps its files untouched.
            --
            -- Keeping it was also what made the bump useless. `pkg_spec` in the
            -- install test carries no version, and the resolver prefers a
            -- version already installed over the index's newest
            -- (pin_target_to_active) -- so with `graphics` having already pulled
            -- the published 0.1.0, a bare `local:nvidia-gl-host-link` resolved
            -- straight back to 0.1.0 and skipped the hook again. Removing the
            -- entry leaves the local index with one answer.
            -- No payload; the interposers are built in install() from the
            -- host's driver. 0.1.2 exists so an already-installed home re-runs
            -- that build and gets the DT_RPATH fix -- install() only runs on
            -- install, so without a new key the fix reaches fresh homes only,
            -- and silently.
            -- 0.1.3: the Vulkan ICD is declared too. Before this the sentinel
            -- wrote the EGL vendor JSON and stopped, so the loader never saw an
            -- ICD in the subos and fell through to the host's /usr/share —
            -- where the NVIDIA manifest names a bare SONAME it cannot load, and
            -- llvmpipe silently won. See install().
            -- 0.1.4: the GBM backend too (lib/gbm/nvidia-drm_gbm.so, the
            -- host's libnvidia-allocator under the name libgbm looks for), so
            -- GBM on an NVIDIA render node finds the driver -- a Luban
            -- machine's GL qemu draws there with egl-headless (xlings WuXian
            -- §7.5; xim:qemu-system-gl). See install().
            -- 1: install() and config() resolve patchelf by its declared
            -- coordinate and run it through system.run (xim-pkgindex#2097).
            ["0.1.4"] = { revision = 1 },
            ["0.1.3"] = { },
            ["0.1.2"] = { },
            ["0.1.1"] = { },
        },
    },
}

import("xim.libxpkg.log")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.libxpkg.subos")
import("xim.libxpkg.elfpatch")
import("xim.pkgindex.sysroot")
import("xim.pkgindex.hostlib")
import("xim.pkgindex.graphics")

-- Where the host keeps its NVIDIA userspace.
--
-- Located by finding libGLX_nvidia.so.0 rather than by guessing a distro
-- layout: the two vendor entry points and their private dependencies are
-- always installed together in one directory, so one hit fixes the rest.
--
-- The probe itself now lives in `hostlib` -- it was written here first, and
-- three other places in this ecosystem asked the same question and answered it
-- differently, two of them wrongly (mcpp#352 is one). One of the three rules it
-- carries is new even here: hostlib ELF-class checks the FALLBACK paths too,
-- so Fedora's 32-bit /usr/lib is refused rather than merely searched last.
local function __probe_nvidia_dir()
    return hostlib.dir_of("libGLX_nvidia.so.0")
end

-- Single-quote for /bin/sh. The generated script embeds two values that come
-- from the filesystem and from /sys, so neither is a literal in this file.
local function __sh_quote(s)
    return "'" .. tostring(s or ""):gsub("'", [[''"'"'']]) .. "'"
end

-- Every NVIDIA userspace file in DIR, by name.
--
-- Enumerated rather than listed: the private libraries are named after the
-- driver version, so a fixed list would be a list of one driver release. The
-- prefixes are the stable part.
--
-- hostlib drops any 32-bit entry, which matters on a biarch host: Fedora
-- installs `libnvidia-glcore.so.<ver>` for both ABIs into two directories, and
-- a driver upgrade that leaves a stale 32-bit sibling in the 64-bit directory
-- would otherwise be linked into this payload and fail at load with
-- `wrong ELF class`.
local function __nvidia_entries(dir)
    return hostlib.entries_with_prefix(dir, {
        "^libnvidia%-",
        "^libGLX_nvidia%.",
        "^libEGL_nvidia%.",
        "^libGLESv1_CM_nvidia%.",
        "^libGLESv2_nvidia%.",
    })
end

-- The self-check, written as a shell script into the payload.
--
-- WHY A PROGRAM AND NOT A DOCTOR RULE
--
-- `xlings self doctor` is the obvious home for this and it is the wrong one:
-- the rule is specific to one package's relationship with one vendor's driver,
-- it changes when that relationship does, and this repo already has three
-- report/repair pairs that drifted because the check and the fix live in
-- different files. A program that ships WITH the package cannot drift from it.
--
-- Shell rather than a compiled probe: there is no compiler at install time, and
-- what it does is compare a file to a file.
local function __write_gl_doctor(dir, kver, done, present)
    local script = path.join(dir, "bin", "xlings-gl-doctor")
    os.mkdir(path.directory(script))
    io.writefile(script, string.format([[#!/usr/bin/env sh
# nvidia-gl-host-link self-check. Generated at install time; do not edit.
#
# Exit 0 when the payload still matches the host it was built against, 1 when it
# does not. "Does not" is not a crash -- GL usually keeps working by resolving
# the vendor's siblings from the host's ld.so cache -- which is exactly why it
# needs saying out loud.
PAYLOAD=%s
STAMP="$PAYLOAD/.host-driver-version"
INSTALLED=%s
INTERPOSED=%d
ENTRYPOINTS=%d
rc=0

live=""
[ -r /sys/module/nvidia/version ] && live=$(cat /sys/module/nvidia/version)
stamped=""
[ -r "$STAMP" ] && stamped=$(cat "$STAMP")

echo "nvidia-gl-host-link"
echo "  payload            $PAYLOAD"
echo "  built for driver   ${stamped:-unknown}"
echo "  host driver now    ${live:-none loaded}"
echo "  interposers        $INTERPOSED/$ENTRYPOINTS entry points"

if [ -z "$live" ]; then
    echo "  ! no NVIDIA kernel module loaded -- GL renders through mesa."
    echo "    That is a normal state; nothing to repair."
elif [ -z "$stamped" ]; then
    # Installed on a machine with no driver, and one has since appeared. Not
    # the same thing as a version change, and the fix is the same command but
    # the reason a user needs to hear is different: nothing is broken, there is
    # simply a GPU here now that this payload was never told about.
    echo "  x an NVIDIA driver ($live) appeared after this package was installed."
    echo "    It links nothing yet, so GL still renders through mesa. Repair:"
    echo "      xlings install graphics        # re-probes and links the driver"
    rc=1
elif [ "$live" != "$stamped" ]; then
    echo "  x host driver changed since install ($stamped -> $live)."
    echo "    The payload's version-named symlinks now dangle. Repair:"
    echo "      xlings install graphics        # re-probes and relinks"
    rc=1
fi

# Dangling links are the visible symptom of the above, and they are worth
# counting separately: a partial driver upgrade leaves some resolvable.
#
# The `[ -e "$f" ] || continue`-style guard on the glob itself is load-bearing:
# with an empty lib/ (the no-driver host, where this package links nothing) an
# unmatched glob stays LITERAL, so the loop body runs once on the pattern
# string, `[ -e ]` is false, and the script reports one dangling entry called
# `*` and exits 1 on a host that is in a perfectly normal state.
dangling=0
for f in "$PAYLOAD"/lib/*; do
    [ "$f" = "$PAYLOAD/lib/*" ] && break        # empty dir: glob did not expand
    [ -e "$f" ] || { dangling=$((dangling+1)); echo "  x dangling  $(basename "$f")"; }
done
[ "$dangling" -gt 0 ] && rc=1

if [ "$INTERPOSED" -lt "$ENTRYPOINTS" ]; then
    echo "  x $((ENTRYPOINTS-INTERPOSED)) entry point(s) were not interposed --"
    echo "    those resolve their dependencies from the HOST."
    rc=1
fi

[ "$rc" -eq 0 ] && echo "  ok"
exit $rc
]], __sh_quote(dir), __sh_quote(kver), done, present))
    system.exec(string.format([[chmod +x "%s"]], script))
end

-- The vendor's entry points: each is the root of a load chain glvnd dlopens by
-- name, and install() puts an interposer at each (see there).
local ENTRY_POINTS = {
    "libEGL_nvidia.so.0",
    "libGLX_nvidia.so.0",        -- GLX vendor AND Vulkan ICD: same file
    "libGLESv1_CM_nvidia.so.1",
    "libGLESv2_nvidia.so.2",
}

-- The host's half of `lib/`, from the host as it is now: a link to every
-- NVIDIA userspace file in NVDIR, and the GBM backend in `lib/gbm`. Links of an
-- earlier driver are removed, and the interposers (regular files) stay, by the
-- generation step every host-link package uses (hostlib.link_set). Run by
-- install() and by config(), which a changed driver version runs again
-- (`host_facts`); NVDIR nil (no driver now) leaves no host link.
--
-- The GBM backend: libgbm picks one by the render node's driver name
-- (`nvidia-drm` -> nvidia-drm_gbm.so) along GBM_BACKENDS_PATH, which names the
-- subos's lib/gbm and nothing of the host's; without it gbm_create_device() on
-- an NVIDIA node falls to Mesa's DRI backend and fails. The host ships it as a
-- link to libnvidia-allocator (libc and libdl only, so our glibc loads it);
-- linked here as the host resolves it.
local function __link_host(dir, nvdir)
    local targets = {}
    for _, name in ipairs(nvdir and __nvidia_entries(nvdir) or {}) do
        targets[name] = path.join(nvdir, name)
    end
    local linked = hostlib.link_set(path.join(dir, "lib"), targets)
    local gbm = nvdir and path.join(nvdir, "gbm", "nvidia-drm_gbm.so")
    local target = gbm and os.isfile(gbm) and os.iorun(string.format([[readlink -f "%s"]], gbm)) or ""
    target = target:gsub("%s+$", "")
    hostlib.link_set(path.join(dir, "lib", "gbm"), target ~= "" and { ["nvidia-drm_gbm.so"] = target } or {})
    return linked
end

-- The driver version the links were generated for, and the self-check that
-- compares it with the module loaded when a program asks (see install()).
-- Counted from the disk, so install() and config() report the same thing: the
-- entry points the host has, and those an interposer answers for.
local function __stamp(dir, nvdir)
    local kver = ""
    if os.isfile("/sys/module/nvidia/version") then
        kver = (io.readfile("/sys/module/nvidia/version") or ""):gsub("%s+$", "")
    end
    local present, done = 0, 0
    for _, name in ipairs(ENTRY_POINTS) do
        if nvdir and os.isfile(path.join(nvdir, name)) then
            present = present + 1
            local own = os.iorun(string.format([[sh -c 'test -f "%s" && ! test -L "%s" && echo own']],
                path.join(dir, "lib", name), path.join(dir, "lib", name))) or ""
            if own:find("own") then done = done + 1 end
        end
    end
    io.writefile(path.join(dir, ".host-driver-version"), kver .. "\n")
    __write_gl_doctor(dir, kver, done, present)
    return kver, done, present
end

function install()
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    os.mkdir(path.join(dir, "lib"))

    local nvdir = __probe_nvidia_dir()
    if not nvdir then
        log.warn("no NVIDIA driver userspace on this host.")
        log.warn("  GL programs will render through mesa (llvmpipe or an")
        log.warn("  open driver). Install the NVIDIA driver with your distro")
        log.warn("  package manager and reinstall this package to use it.")
        -- The self-check STILL ships, and this early return is exactly why.
        --
        -- Declaring `programs = {"xlings-gl-doctor"}` makes xlings verify after
        -- install that the package registered what it promised. Returning here
        -- without writing the script failed that check on every host WITHOUT an
        -- NVIDIA driver -- which is most of them, including every CI runner --
        -- and took `graphics` and `godot` down with it, three failures from one
        -- cause. Measured on the first CI run this package ever had on a
        -- machine with no GPU; a local machine that HAS the driver cannot
        -- reproduce it, which is the whole reason that path needs a test.
        --
        -- The script already handles this state: no kernel module loaded is
        -- reported as normal, with nothing to repair. A sentinel's no-driver
        -- path must be a complete install, not a shorter one.
        __stamp(dir, nil)
        return true
    end

    local linked = __link_host(dir, nvdir)

    -- What the vendor needs from OUR packages, in its own directory.
    --
    -- `lib/` above is the host's, and nothing of ours is mixed into it: a
    -- reader, a `ls`, and `exports.runtime.libdirs` can all tell the two
    -- apart, and only the host half is what consumers of this package are
    -- offered. This half exists for one reader, the dynamic loader.
    --
    -- Why it has to be gathered at all. glvnd dlopens libEGL_nvidia by
    -- absolute path, so the vendor's dependencies are searched against the
    -- process's paths — and the vendor is the host's file, so it cannot carry
    -- an RPATH we control the way every other library in this stack does. It
    -- needs a search path. A search path can name several directories, so the
    -- gathering is not for want of room; it is that `subos.env` can only
    -- resolve `${pkgdir}` for the package making the declaration, and there
    -- is no syntax for "a dependency's payload directory". The alternative —
    -- writing absolute paths into the value — gives up exactly the property
    -- the placeholders exist for, that a manifest describes more than the
    -- machine that wrote it.
    --
    -- And this package's directories, not `<subos>/lib`. Everything else in
    -- the stack resolves through payload directories, which the dependency
    -- graph pins; the subos lib directory holds whatever that subos happens
    -- to contain. Installed into a subos without libX11, `<subos>/lib` would
    -- be quietly short of it and the vendor would fail to load, three layers
    -- from the cause.
    --
    -- The interposer, in place of a gathered dependency directory.
    --
    -- What used to be here: a hand-written table of SONAMEs symlinked into
    -- `lib/xlings-deps/`, put on LD_LIBRARY_PATH so the vendor could find
    -- them. It worked, and it had two costs that could not be paid off by
    -- getting the table right.
    --
    -- The table was a list of what someone thought of, and it was missing
    -- libm, libdrm, libgbm, libgcc_s and libwayland-* -- all of which were
    -- therefore coming from the HOST, silently, which is the leak this
    -- package exists to close (R7).
    --
    -- And LD_LIBRARY_PATH has no scope. Every child of the subos shell
    -- inherits it, and most of them are host binaries on the host loader.
    -- That is how a libc in that directory once returned a /bin/bash that
    -- died of SIGSEGV before printing a character.
    --
    -- An interposer replaces both. It is ~9 KB of empty object with the
    -- vendor's SONAME, NEEDing the real vendor by absolute path so dlsym
    -- still reaches its entry points, and carrying DT_RPATH -- transitive
    -- along the load chain, where DT_RUNPATH is not -- naming the closure the
    -- RESOLVER computed. No table, and nothing on any global variable.
    --
    -- Measured on this host, 2026-08-06: with LD_LIBRARY_PATH carrying only
    -- the host driver directory, GL_RENDERER came back
    -- `NVIDIA GeForce RTX 4080/PCIe/SSE2` and the probe read back the pixel it
    -- drew. The same subos with neither mechanism renders on llvmpipe.
    --
    -- PRECONDITION: an interposer may only be loaded by a consumer whose
    -- INTERP points into our payload. That is why only OUR vendor JSON below
    -- names it -- the host's own glvnd keeps using the host's own vendor, and
    -- both rules hold at once. Handing one to a host binary fails as
    -- `librt.so.1: undefined symbol: __pointer_chk_guard, version
    -- GLIBC_PRIVATE`, which is the loader/libc split from the direction the
    -- same-source assertion cannot see.
    --
    -- EVERY entry point, not the one that was tested. glvnd dlopens each
    -- vendor library BY NAME, so each is the ROOT of its own load chain, and
    -- DT_RPATH is transitive only DOWN a chain -- never across to another
    -- root. Interposing libEGL alone left GLX, GLESv1 and GLESv2 as plain
    -- symlinks into /usr/lib, and an EGL probe could not see it: EGL passed
    -- while `glxinfo` still resolved the vendor's deps from the host.
    -- libGLX_nvidia.so.0 is also the Vulkan ICD, so that one root carries two
    -- APIs.
    local has_interposer = type(elfpatch.host_link_interposer) == "function"
    local present, done = {}, {}
    for _, name in ipairs(ENTRY_POINTS) do
        local vendor_real = path.join(nvdir, name)
        if os.isfile(vendor_real) then
            table.insert(present, name)
            if has_interposer then
                local out = path.join(dir, "lib", name)
                elfpatch.host_link_interposer{
                    vendor = vendor_real,
                    out    = out,
                    soname = name,
                }
                -- DT_RPATH, not DT_RUNPATH. One word, and the whole package
                -- turns on it.
                --
                -- The comment above already says why: RPATH is transitive
                -- along the load chain, RUNPATH is not. The interposer NEEDs
                -- the real vendor by absolute path, so the object that then
                -- looks up libnvidia-glsi / libX11 / libc is the HOST's
                -- vendor library -- which has no search path of its own
                -- (`readelf -d` on it: zero RPATH/RUNPATH entries). With
                -- RUNPATH the interposer's paths do not reach that lookup at
                -- all, and glibc falls back to a cache baked with the build
                -- machine's prefix plus an empty system path. Nothing is
                -- found, glvnd swallows the dlopen error, and the only thing
                -- a user sees is `GLX: No GLXFBConfigs returned`.
                --
                -- `elfpatch.host_link_interposer` emits RUNPATH today
                -- (xlings), so this restores the tag the design calls for.
                -- Measured on an NVIDIA 550.144.03 host, driving an imgui +
                -- GLFW window through the hermetic stack:
                --
                --   RUNPATH (as emitted) : GLFW error 65542, exit 11
                --   RPATH   (this line)  : exit 0, libGLX_nvidia initialised
                --
                -- Nothing else changed between those two runs.
                -- `--print-rpath` prints DT_RUNPATH too, so this reads what
                -- the interposer got and writes it back under the other tag.
                -- Deliberately not a hand-built path list: the value is the
                -- closure the RESOLVER computed, and a second copy of that
                -- computation here would drift from it.
                -- patchelf by ABSOLUTE PATH, not by name.
                --
                -- It is a declared BUILD dep, and build deps are placed in the
                -- store WITHOUT being activated in the subos workspace -- so
                -- `patchelf` is not on PATH here, and `os.iorun` returns nil.
                -- `rp` then became "", the `#rp > 0` guard skipped the rewrite
                -- entirely, and the package installed reporting success with
                -- the tag it was built with. `pkginfo.build_dep` exists for
                -- exactly this and hands back the payload's bin dir.
                --
                -- Measured on an NVIDIA 550.144.03 host (openxlings/xlings#525):
                -- with DT_RUNPATH the host vendor's own closure resolves
                -- nowhere -- `libnvidia-glsi.so.550.144.03` searched against an
                -- empty system path -- glvnd swallows the dlopen error and GLX
                -- reports no FBConfig. Flipping the one tag, changing nothing
                -- else, produced `GL_RENDERER: NVIDIA GeForce RTX 4080/PCIe/SSE2`
                -- through our own interposer.
                -- Asked for BY THE COORDINATE AS DECLARED, with the bare name
                -- as a fallback.
                --
                -- libxpkg 0.0.57 refuses a bare name against explicit
                -- dependency stores -- it does not say which namespace -- and
                -- the refusal surfaced here as `config hook returned false`
                -- with the interposer left at DT_RUNPATH, i.e. the exact
                -- silent-software-rendering failure the block below exists to
                -- prevent, arriving through the code meant to prevent it.
                --
                -- Both spellings are tried because this recipe is served to
                -- clients older than that change too, and those resolve the
                -- bare name and nothing else. Order matters: qualified first,
                -- so a current client never depends on the legacy path.
                --
                -- Asked for by the declared coordinate WITH its version, which
                -- resolves in every hook on every client (xim-pkgindex#2097),
                -- and run through system.run: "" is the only signal that the
                -- tool did not run, and the sandbox a released client gives a
                -- hook has no os.exec.
                local pe = "patchelf"
                local bd = pkginfo.build_dep(PATCHELF_NAME, PATCHELF_VERSION)
                if bd and bd.bin then pe = path.join(bd.bin, "patchelf") end

                local rp = system.run(string.format(
                    [["%s" --print-rpath "%s"]], pe, out)).out
                rp = rp and rp:trim() or ""
                if #rp > 0 then
                    system.run(string.format(  -- exec-quoting-ok: %q quotes the two paths
                        [["%s" --force-rpath --set-rpath %q %q]], pe, rp, out))
                else
                    -- Do not continue. Without the rewrite this file is a
                    -- vendor library that cannot load its own vendor, and the
                    -- symptom appears three layers away as a missing FBConfig.
                    log.error("nvidia-gl-host-link: cannot read %s's RPATH "
                              .. "(patchelf not resolvable at %s). The "
                              .. "interposer would keep DT_RUNPATH and GL "
                              .. "would render in software.", name, pe)
                    return false
                end
                -- Say so when it did not happen.
                --
                -- Both steps above are inside `try` or depend on a patchelf
                -- this install did not put on PATH, and a silent skip here
                -- reproduces the exact failure this change exists to remove --
                -- with nothing in the log to distinguish it from success. The
                -- symptom is three layers away by then (`GLX: No GLXFBConfigs
                -- returned`, from glvnd, which swallows the dlopen error).
                local tag = system.run(string.format([[readelf -d "%s"]], out)).out
                if tag == "" then tag = nil end
                -- FAIL, do not warn.
                --
                -- This used to warn and continue, and a warning in a
                -- twenty-two-package install is a line that scrolls past. The
                -- package then ships an interposer that silently renders in
                -- software -- llvmpipe and an RTX 4080 draw the same pixels,
                -- so nothing downstream can tell either.
                --
                -- `tag` is nil when readelf is absent, which is NOT evidence
                -- of the tag being wrong; that case stays a warning. A tag we
                -- could read and that is not DT_RPATH is a definite no.
                if tag == nil then
                    log.warn("nvidia-gl-host-link: cannot verify %s's tag "
                             .. "(readelf unavailable); if it kept DT_RUNPATH "
                             .. "GL will render in software", name)
                elseif not tag:find("(RPATH)", 1, true) then
                    log.error("nvidia-gl-host-link: %s still carries "
                              .. "DT_RUNPATH after the rewrite. RUNPATH is not "
                              .. "transitive, so the host vendor -- which has "
                              .. "no search path of its own -- resolves none "
                              .. "of its dependencies, and GL falls back to "
                              .. "software rendering with no other symptom "
                              .. "than a missing FBConfig.", name)
                    return false
                end
                table.insert(done, name)
            end
        end
    end
    -- Total, or loud. An entry point the host HAS and we did not interpose is
    -- still sitting there as a symlink into /usr/lib -- it works, by resolving
    -- the vendor's dependencies from the host, which is the thing this package
    -- exists to stop. That must not be reported the same way as success.
    if #done < #present then
        local missed = {}
        for _, name in ipairs(present) do
            local ok = false
            for _, d in ipairs(done) do if d == name then ok = true end end
            if not ok then table.insert(missed, name) end
        end
        if not has_interposer then
            log.warn("this xlings is too old for elfpatch.host_link_interposer "
                     .. "(libxpkg 0.0.52); the NVIDIA vendor's dependencies "
                     .. "will resolve from the HOST. Run `xlings self update` "
                     .. "and reinstall this package.")
        end
        log.warn("not interposed: %s -- these resolve their dependencies from "
                 .. "the host", table.concat(missed, ", "))
    end
    if #present == 0 then
        log.warn("no NVIDIA vendor libraries under %s; GL will fall back to mesa", nvdir)
    end

    -- The glvnd vendor JSON, written rather than linked.
    --
    -- The host's own 10_nvidia.json says `"library_path": "libEGL_nvidia.so.0"`
    -- — a bare SONAME, which is correct on a host with an ld.so cache and
    -- wrong in a subos, where it would either fail to resolve or resolve
    -- against something else. Same rewrite mesa does to its 50_mesa.json, and
    -- for the same reason: a bare name here is a way for the host's stack to
    -- get back in through the door we closed.
    local egldir = path.join(dir, "share", "glvnd", "egl_vendor.d")
    os.mkdir(egldir)
    io.writefile(path.join(egldir, "10_nvidia.json"), string.format([[{
    "file_format_version" : "1.0.0",
    "ICD" : {
        "library_path" : "%s"
    }
}
]], path.join(dir, "lib", "libEGL_nvidia.so.0")))

    -- The VULKAN ICD, by exactly the same argument, and it was missing.
    --
    -- `libGLX_nvidia.so.0` is both the GLX vendor and the Vulkan ICD — one
    -- file, two roles, which is why the symlink above already covers it. What
    -- was absent was the DECLARATION: this package wrote the EGL vendor JSON
    -- and stopped, so the Vulkan loader never saw an ICD inside the subos and
    -- fell through to scanning the host's /usr/share.
    --
    -- MEASURED, before and after (`--sandbox --gpu`, this machine):
    --
    --   without this   devices = 1  ->  llvmpipe (LLVM 20.1.2)
    --   with it        devices = 1  ->  NVIDIA GeForce RTX 4080
    --
    -- The failure it fixes is the bad kind: the host's own nvidia_icd.json is
    -- reachable through XDG_DATA_DIRS and names a bare `libGLX_nvidia.so.0`,
    -- which the loader tries and drops (`libXext.so.6: cannot open shared
    -- object file`, because a host vendor's dependencies do not resolve inside
    -- the subos). It then reaches the host's lvp_icd.json, whose llvmpipe HAS
    -- few enough dependencies to load — so the program gets a SOFTWARE
    -- rasteriser and nothing anywhere says the GPU was dropped.
    --
    -- Absolute `library_path` for the same reason as the EGL JSON above: this
    -- package's own symlink, not a bare SONAME the host could answer.
    local vkdir = path.join(dir, "share", "vulkan", "icd.d")
    os.mkdir(vkdir)
    io.writefile(path.join(vkdir, "10_nvidia.json"), string.format([[{
    "file_format_version" : "1.0.0",
    "ICD" : {
        "library_path" : "%s",
        "api_version" : "1.3.277"
    }
}
]], path.join(dir, "lib", "libGLX_nvidia.so.0")))

    -- The driver version this payload was built against, recorded.
    --
    -- Everything above adapts to the host AT INSTALL TIME and is then never
    -- re-checked. When the host driver is upgraded, every `*.550.144.03`
    -- symlink in this payload dangles and the `4/4` printed below was computed
    -- for a driver that is gone -- and nothing says so, because a dangling
    -- entry on a search path is skipped in silence and the vendor's siblings
    -- are then resolved from the host's ld.so cache instead. It usually still
    -- renders; in a sandbox or an empty-host container it does not.
    --
    -- A distribution does not need this: the kernel module and its userspace
    -- are one package version there, and DKMS rebuilds on kernel upgrade, so
    -- the pair is an INSTALL-TIME INVARIANT. We do not own the kernel module,
    -- so the same invariant can only be a RUN-TIME CHECK -- which is what the
    -- stamp plus `xlings-gl-doctor` are. Flatpak reads the same file for the
    -- same reason (`enable-if: active-gl-driver`).
    local kver = __stamp(dir, nvdir)

    -- Both numbers, and the interposers as a FRACTION of the entry points the
    -- host actually has. Reporting only the symlink count would make "the
    -- vendor's dependencies resolve to our payloads" and "they resolve to the
    -- host's" produce identical output -- and the second one still renders,
    -- just on llvmpipe. A bare "yes" would do the same thing one level in:
    -- one interposer out of four reads as success, and the three uncovered
    -- roots are exactly the APIs nobody probed.
    --
    -- With the driver version, because the fraction is only true for the driver
    -- it was measured against.
    log.info("nvidia-gl-host-link → %s (driver %s, %d host libraries linked, "
             .. "interposers: %d/%d%s) ✓",
             nvdir, kver ~= "" and kver or "unknown", linked, #done, #present,
             #present > 0 and "" or " — no vendor, GL falls back to mesa")
    return true
end

-- Re-assert DT_RPATH on every interposer, at CONFIG time.
--
-- install() already does this rewrite, and it does not survive: xlings runs
-- its declarative elfpatch pass AFTER the install hook, and that pass emits
-- DT_RUNPATH. So the tag this package depends on is set, then silently
-- reverted, and the package reports success.
--
-- Measured (openxlings/xlings#525): after a full install the interposer still
-- carried DT_RUNPATH with no error and no warning, while running the recipe's
-- exact patchelf command by hand flipped it and produced
-- `GL_RENDERER: NVIDIA GeForce RTX 4080/PCIe/SSE2`. The asymmetry that names
-- the cause: libglvnd's RPATH edit, which lives in config(), persisted -- this
-- one, in install(), did not.
--
-- RUNPATH is not transitive, and the host vendor behind the interposer has no
-- search path of its own, so with the wrong tag it resolves none of its own
-- closure -- `libnvidia-glsi` against an empty system path -- and glvnd
-- swallows the dlopen error. The only symptom is a missing FBConfig, three
-- layers away.
--
-- Idempotent: a file already carrying DT_RPATH is left alone.
function __force_rpath_on_interposers(dir)
    -- By the declared coordinate WITH its version: config() of a client before
    -- libxpkg 0.0.76 answers a name-only lookup with nothing and printed a
    -- `dep_install_dir` error (xim-pkgindex#2097).
    local bd = pkginfo.build_dep(PATCHELF_NAME, PATCHELF_VERSION)
    if not (bd and bd.bin and os.isfile(path.join(bd.bin, "patchelf"))) then
        log.error("%s is not in this home's store; `xlings install %s "
                  .. "--reconfig` installs it and tags the interposers",
                  PATCHELF, package.name)
        return false
    end
    local pe = path.join(bd.bin, "patchelf")

    -- ONLY the GLX vendor. Measured, three ways, on an NVIDIA 550.144.03 host
    -- with verify-host-link.sh (probes built with DEFAULT dtags):
    --
    --   all four RUNPATH (before any of this)   5 failed, 7 passed
    --   all four RPATH                          2 failed, 10 passed
    --   GLX only RPATH                          1 failed, 11 passed
    --
    -- GLX needs it because its vendor is reached by a bare-SONAME dlopen from
    -- inside libGLX.so.0, and the host vendor behind our interposer carries no
    -- search path of its own -- only a TRANSITIVE tag reaches its closure.
    --
    -- EGL does not, and is HARMED by it. Its vendor is named by an absolute
    -- path in the glvnd JSON, so its closure already resolves; DT_RPATH is
    -- transitive, so forcing it here pushes our farm and glibc lib64 into
    -- every lookup libEGL_nvidia makes below itself, and `eglInitialize`
    -- fails outright. Same reason the farm must never enter an executable's
    -- RPATH -- one level down, and for a library.
    --
    -- GLES1/GLES2 are left alone for the same reason as EGL: nothing measured
    -- says they need it, and "every entry point" is the rule for INTERPOSING,
    -- not for tagging.
    local names = { "libGLX_nvidia.so.0" }
    for _, name in ipairs(names) do
        local f = path.join(dir, "lib", name)
        if os.isfile(f) then
            -- system.run's output is "" on failure -- so an empty result is
            -- the ONLY signal that the tool did not run.
            local before = system.run(string.format([[readelf -d "%s"]], f)).out
            if before == "" then
                log.warn("cannot read %s's dynamic tags; if it kept DT_RUNPATH "
                         .. "GL renders in software", name)
            elseif not before:find("(RPATH)", 1, true) then
                local rp = system.run(string.format([["%s" --print-rpath "%s"]], pe, f)).out
                rp = rp and rp:trim() or ""
                if rp == "" then
                    log.error("cannot read %s's RPATH (patchelf not usable at "
                              .. "%s); the interposer would keep DT_RUNPATH and "
                              .. "GL would render in software", name, pe)
                    return false
                end
                system.run(string.format([["%s" --force-rpath --set-rpath %q %q]],  -- exec-quoting-ok: %q quotes the two paths
                                         pe, rp, f))
                local after = system.run(string.format([[readelf -d "%s"]], f)).out
                if not (after ~= "" and after:find("(RPATH)", 1, true)) then
                    log.error("%s still carries DT_RUNPATH after the rewrite; "
                              .. "the host vendor behind it cannot resolve its "
                              .. "own dependencies and GL falls back to "
                              .. "software rendering", name)
                    return false
                end
                log.info("interposer tag: %s -> DT_RPATH", name)
            end
        end
    end
    return true
end

function config()
    local dir = pkginfo.install_dir()
    local tag = package.name .. "@" .. pkginfo.version()

    -- Before anything else: without the right tag nothing below matters.
    if not __force_rpath_on_interposers(dir) then return false end

    -- The host's links as the driver is now, before they are declared below.
    -- This is the step a changed `host_facts` runs again: after a driver
    -- upgrade the links install() made name the previous driver's files.
    local nvdir = __probe_nvidia_dir()
    __link_host(dir, nvdir)
    local _, done, present = __stamp(dir, nvdir)
    if done < present then
        log.warn("nvidia-gl-host-link: %d of %d NVIDIA entry points have no interposer "
                 .. "(the driver was installed after this package); they resolve their "
                 .. "dependencies from the host until the package is installed again "
                 .. "(`xlings remove nvidia-gl-host-link`, then `xlings install "
                 .. "nvidia-gl-host-link`), which builds them", present - done, present)
    end

    xvm.add(package.name)

    -- Into `<subos>/lib` like every other library in the stack. Symlinking
    -- them under the payload is not enough: glvnd dlopens the vendor by
    -- absolute path, and the vendor's own dependencies are then searched
    -- against the process's paths, not the payload's. Without this the
    -- vendor fails to load on `libpthread.so.0` — which our glibc provides
    -- and the subos lib directory is where it lives.
    sysroot.declare_libs(dir, "lib", tag, pkginfo.version())

    -- The self-check, on PATH inside the subos.
    --
    -- Registered only when it exists: install() writes it unconditionally, but
    -- a payload from an older release will not have it and `xvm.add` on a
    -- missing file registers a program that fails to dispatch.
    if os.isfile(path.join(dir, "bin", "xlings-gl-doctor")) then
        xvm.add("xlings-gl-doctor", {
            bindir   = path.join(dir, "bin"),
            filename = "xlings-gl-doctor",
            binding  = tag,
        })
    end

    -- The vendor JSON into the ONE shared directory in the subos, not this
    -- payload's own.
    --
    -- What this fixes. libglvnd scans `__EGL_VENDOR_LIBRARY_DIRS` in list order
    -- and sorts files WITHIN a directory by name -- so with two directories the
    -- `10_nvidia` < `50_mesa` convention meant nothing, and NVIDIA-before-mesa
    -- held only because xlings sorts providers by binding string and
    -- `mesa@...` < `nvidia-gl-host-link@...`. Correct by alphabet. One shared
    -- directory puts the decision back on the filename, which is what the
    -- number in `10_nvidia.json` is for and how the host does it.
    graphics.declare_egl_vendor(dir,
        "share/glvnd/egl_vendor.d/10_nvidia.json", tag)

    -- Its GBM backend, beside Mesa's in the subos's lib/gbm (one file: the
    -- directory is Mesa's too).
    if os.isfile(path.join(dir, "lib", "gbm", "nvidia-drm_gbm.so")) and xvm.files then
        xvm.files{ src = "lib/gbm/nvidia-drm_gbm.so", dst = path.join(graphics.GBM_DIR, "nvidia-drm_gbm.so"), binding = tag }
    end

    -- …and the Vulkan ICD into the SAME shared directory, by the same rule.
    -- `10_` beats mesa's `50_` there exactly as it does for EGL, so a machine
    -- with both gets the NVIDIA driver and one with only mesa still works.
    graphics.declare_vulkan_icd(dir, "share/vulkan/icd.d", tag)

    -- Vendor directory AND the share tree. It used to be the vendor directory
    -- only, with the reason stated as "this package has no `share/` tree, so
    -- declaring XDG_DATA_DIRS from here would name a path it does not fill".
    -- That was true and is not any more: the Vulkan ICD above IS a share tree,
    -- and XDG_DATA_DIRS is how the Khronos loader finds `vulkan/icd.d`.
    --
    -- Declaring it here rather than leaning on mesa's declaration matters for
    -- the NVIDIA-only case: a subos with this package and no mesa would
    -- otherwise stage an ICD that nothing tells the loader to look for.
    --
    -- prepend, and both packages declaring the same value is intended:
    -- `prepend` de-duplicates, and either package being absent must not remove
    -- the directory for the other.
    graphics.declare_subos_env(tag, graphics.EGL_VENDOR_AND_ICD)

    -- No LD_LIBRARY_PATH. It used to be here, and it was the one place
    -- in this stack that needed a library SEARCH PATH rather than an
    -- RPATH -- because the vendor is the host's file and a file we do not
    -- own is a file we cannot patch.
    --
    -- The interposer is a file we DO own, sitting between the loader and
    -- the vendor, so the RPATH goes there and the search path is not
    -- needed at all. What went away with it is the part that had no
    -- scope: LD_LIBRARY_PATH is inherited by every child of the subos
    -- shell, and most of them are host binaries on the host loader.
    --
    -- The host driver directory is NOT declared here either. The vendor
    -- dlopens its own siblings (libnvidia-glcore, libnvidia-eglcore, …)
    -- by bare SONAME at runtime, and those must come from the host to
    -- match its kernel module -- but the host loader finds them through
    -- its own ld.so cache, without help from us.
    return true
end

function uninstall()
    xvm.remove(package.name)
    return true
end
