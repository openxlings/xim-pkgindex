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
            -- What the driver opens by bare name besides its own libraries:
            -- the runtime's loader serves them from its cache, after the
            -- driver directory, to every process (exports below; xlings
            -- design 2026-12-18 D165-D167, measured on NVIDIA 580: X11, EGL,
            -- GLX, Vulkan and GTK 4 on GskNglRenderer). glibc 2.44.3 is the
            -- first runtime whose loader reads a cache beside itself.
            deps = {
                runtime = {
                    "xim:glibc@>=2.44.3",
                    "xim:libglvnd@>=1.7",
                    "xim:libX11@>=1.8",
                    "xim:libXext@>=1.3",
                    "xim:libxcb",
                    "xim:libdrm",
                    "xim:wayland",
                    -- libgbm, for the EGL GBM platform
                    "xim:mesa",
                },
            },
            -- The host's driver directory is served by the runtime's loader to
            -- every process by name; it is on no consumer's search path.
            exports = {
                runtime = { host_libdirs = { "lib" }, libdirs = {} },
            },
            ["latest"] = { ref = "0.2.0" },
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
            -- 0.2.0: the driver is reached through the runtime loader's cache
            -- (exports.runtime.host_libdirs, xlings 2026.12.18.1), not through
            -- interposers carrying DT_RPATH: every entry point is a link, the
            -- vendor manifests name the links, and nothing is declared into
            -- the SubOS's lib. No patchelf, no interposer-stub.
            ["0.2.0"] = { },
            -- 1: install() and config() resolve patchelf by its declared
            -- coordinate and run it through system.run (xim-pkgindex#2097).
            -- floor: an r0 install was patched only on a host that had a patchelf.
            ["0.1.4"] = { revision = 1, floor = 1 },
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
echo "  entry points       $INTERPOSED/$ENTRYPOINTS linked"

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
-- name; each is a link to the host's file.
local ENTRY_POINTS = {
    "libEGL_nvidia.so.0",
    "libGLX_nvidia.so.0",        -- GLX vendor AND Vulkan ICD: same file
    "libGLESv1_CM_nvidia.so.1",
    "libGLESv2_nvidia.so.2",
}

-- The host's half of `lib/`, from the host as it is now: a link to every
-- NVIDIA userspace file in NVDIR, and the GBM backend in `lib/gbm`. Links of an
-- earlier driver are removed, by the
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
-- entry points the host has, and those linked here.
local function __stamp(dir, nvdir)
    local kver = ""
    if os.isfile("/sys/module/nvidia/version") then
        kver = (io.readfile("/sys/module/nvidia/version") or ""):gsub("%s+$", "")
    end
    local present, done = 0, 0
    for _, name in ipairs(ENTRY_POINTS) do
        if nvdir and os.isfile(path.join(nvdir, name)) then
            present = present + 1
            if os.isfile(path.join(dir, "lib", name)) then done = done + 1 end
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

    -- Every entry point is a link to the host's file (above). The driver
    -- opens its own libraries and their dependencies by bare name; the
    -- runtime's loader answers from its cache, which holds this package's
    -- lib/ and the closure declared in `deps` (exports.runtime.host_libdirs).
    local present = {}
    for _, name in ipairs(ENTRY_POINTS) do
        if os.isfile(path.join(nvdir, name)) then table.insert(present, name) end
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

    -- With the driver version, because the count is only true for the driver
    -- it was measured against.
    log.info("nvidia-gl-host-link → %s (driver %s, %d host libraries linked, "
             .. "entry points: %d%s) ✓",
             nvdir, kver ~= "" and kver or "unknown", linked, #present,
             #present > 0 and "" or " — no vendor, GL falls back to mesa")
    return true
end

function config()
    local dir = pkginfo.install_dir()
    local tag = package.name .. "@" .. pkginfo.version()

    -- The host's links as the driver is now, before they are declared below.
    -- This is the step a changed `host_facts` runs again: after a driver
    -- upgrade the links install() made name the previous driver's files.
    local nvdir = __probe_nvidia_dir()
    __link_host(dir, nvdir)
    __stamp(dir, nvdir)

    xvm.add(package.name)

    -- Nothing into `<subos>/lib`: the driver is served by the runtime's
    -- loader by name, and a consumer's search path holds only our libraries.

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

    -- No LD_LIBRARY_PATH and no RPATH: the host driver directory reaches
    -- every process through the runtime loader's cache, and nothing else of
    -- the host does.
    return true
end

function uninstall()
    xvm.remove(package.name)
    return true
end
