package = {
    spec = "2",

    homepage = "https://github.com/microsoft/wslg",
    name = "wsl-gl-host-link",
    description = "Sentinel: links WSL2's host D3D12/DXCore userspace so mesa's d3d12 driver can reach the Windows GPU",

    authors = {"xlings contributors"},
    -- The recipe. The libraries it links to are Microsoft's, shipped as part of
    -- Windows and mounted into the distribution by WSL; this package neither
    -- copies nor redistributes them.
    licenses = {"Apache-2.0"},
    repo = "https://github.com/openxlings/xim-pkgindex",

    type = "package",
    archs = {"x86_64"},
    status = "stable",
    categories = {"graphics", "gpu", "wsl", "lib"},
    keywords = {"wsl", "wsl2", "d3d12", "dxcore", "opengl", "host-link", "sentinel"},

    -- The host files the links are generated from (xpkg manifest v1 §3.2): the
    -- D3D12 userspace and the NVIDIA CUDA library WSL places in
    -- /usr/lib/wsl/lib, which a Windows graphics-driver update replaces. A
    -- client from xlings 2026.11.23.1 records them after config() and runs
    -- config() again where they read differently; config() links the directory
    -- as it is then (__link_wsl). An absent file is a recorded state too, so a
    -- host that gains the D3D12 userspace is configured again. An older client
    -- ignores the field.
    host_facts = {
        linux = { "/usr/lib/wsl/lib/libd3d12core.so", "/usr/lib/wsl/lib/libcuda.so.1" },
    },

    -- ─────────────────────────────────────────────────────────────────────
    -- The second userspace dependency the graphics stack keeps on the host,
    -- and the reason is the same as NVIDIA's: it is the half of a driver whose
    -- other half we do not own.
    --
    -- In WSL2 there is no native DRM driver for the GPU. The GPU is reached
    -- through `/dev/dxg`, a character device provided by the `dxgkrnl` module,
    -- and the userspace half is `libd3d12core.so` / `libdxcore.so` --
    -- closed-source binaries that ship as part of WINDOWS and are mounted by
    -- WSL at /usr/lib/wsl/lib. Mesa reaches them through its `d3d12` gallium
    -- driver.
    --
    -- WITHOUT THIS PACKAGE
    --   A GL program in a subos on WSL2 renders on llvmpipe, silently. That is
    --   the same shape as an Intel machine with no `iris`: it works, on the CPU,
    --   and nothing says the GPU was available.
    --
    -- WHY THIS PACKAGE HAS NO INTERPOSER, AND WHY A SYMLINK IS NOT ENOUGH
    --   glvnd dlopens a vendor library BY NAME, so `libGLX_nvidia.so.0` is its
    --   own load-chain root with no search path of ours anywhere above it --
    --   hence the interposer there. Nothing like that is needed here.
    --
    --   What opens the D3D12 userspace is `libgallium-25.0.7.so`: it embeds
    --   the names `libd3d12.so` and `libdxcore.so` and imports `dlopen`.
    --   `libdril_dri.so` contains neither name, so the earlier claim here --
    --   that `d3d12_dri.so` (a symlink to `libdril_dri.so`) is the caller and
    --   its search path serves the lookup -- was wrong.
    --
    --   A symlink in `<subos>/lib` does not reach the lookup either. mesa's
    --   libraries carry `DT_RUNPATH` (`RUNPATH [$ORIGIN]` in the shipped
    --   asset), not `DT_RPATH`, and DT_RUNPATH serves only the lookups of the
    --   object that carries it. On top of that the bridge is a DEPENDENT of
    --   mesa, so it is never on mesa's search path by construction. Measured
    --   consequence: on WSL2 a GL program in a subos rendered on llvmpipe.
    --
    --   The fix lives in the assembler: `graphics.config()` appends this
    --   package's `lib/` to libgallium's RUNPATH (design section 3,
    --   libs/graphics.lua `wire_host_bridge`). DT_RUNPATH does serve the
    --   carrier's OWN dlopen, which is exactly this lookup. No interposer, no
    --   LD_LIBRARY_PATH.
    --
    --   The FILE half is still asserted here, and it did not hold until
    --   25.0.7.2: 25.0.7.1 shipped no `d3d12_dri.so` at all, so "verified on
    --   the shipped payload" was never true of the very driver this package
    --   exists to feed. config() checks for the file rather than assuming it
    --   (mcpp-community/mcpp#382).
    --
    -- WHY THE LINKS MUST BE OURS AND NOT THE HOST'S ld.so.cache
    --   WSL makes /usr/lib/wsl/lib visible to the HOST loader through
    --   /etc/ld.so.conf.d. Our processes run on our own glibc with its own
    --   hermetic ld.so.cache, which does not contain that path -- the same fact
    --   godot's recipe records ("xim's ld.so.cache is hermetic and does NOT see
    --   /lib/x86_64-linux-gnu").
    --
    -- WHEN THE HOST IS NOT WSL2
    --   install() succeeds and links nothing, config() declares nothing. That
    --   is the sentinel contract, and it is load-bearing here: this package is a
    --   dependency of `graphics`, so it is installed on EVERY machine that
    --   installs the stack. A sentinel with a side effect on a host it does not
    --   apply to would be a regression for everyone.
    --
    -- Design: xlings/.agents/docs/2026-08-07-graphics-experience-industry-survey-and-plan.md §A9
    xpm = {
        linux = {
            -- The split form, spelled out. A `deps` table with an array part
            -- makes every client before libxpkg 0.0.52 take the legacy branch:
            -- `build` is dropped and the runtime entries are copied into
            -- build_deps in its place, with nothing reporting it.
            deps = {
                runtime = {
                    -- mesa is what loads the borrowed libraries: the `d3d12`
                    -- gallium driver module lives in its payload. Without mesa
                    -- there is no consumer for anything this package links.
                    -- BARE, no range, and that is measured rather than
                    -- stylistic: mesa's version is `25.0.7.1` -- four
                    -- components, upstream's three plus ours, deliberately (see
                    -- that recipe) -- and the resolver's range comparison
                    -- cannot parse a four-component version at all. Both
                    -- `@>=25.0.7` and `@>=25.0.7.1` resolve to
                    -- "package not found", which reads as a missing package
                    -- rather than an unparseable constraint.
                    --
                    -- A bare namespaced name means "whatever mesa this home
                    -- resolves", which is what a lower bound was trying to say.
                    "xim:mesa",
                    -- The first runtime whose loader reads a cache beside
                    -- itself (exports below).
                    "xim:glibc@>=2.44.3",
                },
            },
            -- libd3d12.so and libdxcore.so are opened by bare name (Mesa's d3d12
            -- driver): the runtime's loader serves this directory to every
            -- process by name (xlings 2026.12.18.1); no consumer's search path
            -- names it, and libgallium is not rewritten.
            exports = {
                runtime = { host_libdirs = { "lib" }, libdirs = {} },
            },
            ["latest"] = { ref = "0.2.0" },
            -- No payload: every file this package installs is a symlink it
            -- creates from what it finds on the host. The version is the
            -- recipe's -- the Windows-side version is whatever Windows has, and
            -- pinning it here would make the package wrong on every machine but
            -- one.
            -- 0.2.0: served through the runtime loader's cache.
            ["0.2.0"] = { },
            ["0.1.0"] = { },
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

-- Where WSL mounts the Windows-side GPU userspace.
--
-- A fixed path, and legitimately so: it is not a distribution layout, it is
-- WSL's own mount point, identical on every distribution WSL supports. It is
-- still ELF-class checked via hostlib rather than trusted.
local WSL_LIBDIR = "/usr/lib/wsl/lib"

-- Is this WSL2, and does it have the D3D12 userspace?
--
-- Two questions, deliberately answered as one: a WSL2 kernel with no GPU
-- passthrough (an old Windows build, or a VM without WDDM) has /dev/dxg absent
-- or the libraries missing, and in that case there is nothing to link and the
-- correct behaviour is the same as "not WSL at all".
--
-- Probed by the LIBRARIES rather than by /proc/version containing "microsoft":
-- the kernel string says which kernel is running, and this package cares
-- whether the userspace half is reachable. A WSL2 kernel booted outside WSL
-- (people do this) would pass the string test and have nothing to link.
local function __probe_wsl_dir()
    -- hostlib asks ldconfig first, which on WSL2 knows this directory (WSL adds
    -- it via /etc/ld.so.conf.d), and falls back to the explicit path for a
    -- distribution whose cache was never built -- a minimal container image
    -- under WSL is exactly that case.
    local dir = hostlib.dir_of("libd3d12core.so", { extra_dirs = { WSL_LIBDIR } })
    if dir then return dir end
    return nil
end

-- Every Windows-side library in DIR.
--
-- The WHOLE set, not the two names that appear in a design document. Same rule
-- as the NVIDIA sentinel and for the same measured reason (R7): a hand-written
-- list is a list of what someone thought of, and the ones it misses come from
-- the host silently. `libd3d12core.so` dlopens `libdxcore.so`, which is a
-- Microsoft file with no RPATH of ours -- so it can only be found if it is in
-- the subos lib directory too.
--
-- `libcuda.so.1` and `libnvidia-ml.so.1` appear here on an NVIDIA WSL2 host.
-- They are linked as well: they are the CUDA half of the same arrangement, and
-- `libcuda-host-link` -- which is what a CUDA consumer depends on -- probes for
-- them through hostlib and therefore already finds them here or on the host.
-- Linking them costs one symlink and removes a second probe path.
local function __wsl_entries(dir)
    return hostlib.entries_with_prefix(dir, { "^lib.*%.so" })
end

-- The links and the recorded state, from the host as it is now: every
-- Windows-side library in the WSL directory, linked by the generation step
-- every host-link package uses (hostlib.link_set), and `.wsl-host`, which
-- config() reads. Run by install() and by config(), which a changed
-- `host_facts` runs again; on a host that is not WSL2 with the D3D12
-- userspace it leaves no link and records `no`.
local function __link_wsl(dir)
    local wsldir = __probe_wsl_dir()
    if not wsldir then
        hostlib.link_set(path.join(dir, "lib"), {})
        -- NOT a failure, and not silent either. On a non-WSL host this is the
        -- expected outcome and the message has to say so, because this package
        -- is installed everywhere `graphics` is.
        log.info("not a WSL2 host with D3D12 userspace (%s) — nothing to link. "
                 .. "GL uses the native driver or llvmpipe.", WSL_LIBDIR)
        io.writefile(path.join(dir, ".wsl-host"), "no\n")
        return
    end

    local names, targets = __wsl_entries(wsldir), {}
    for _, name in ipairs(names) do targets[name] = path.join(wsldir, name) end
    hostlib.link_set(path.join(dir, "lib"), targets)

    -- The glibc floor of the borrowed set, measured rather than assumed.
    --
    -- This is the line between "borrowing" and "chasing versions" -- the whole
    -- argument for taking a driver from the host rather than shipping one.
    -- NVIDIA's userspace requires at most GLIBC_2.10, which is why borrowing it
    -- is safe forever. Microsoft documents these libraries as compatible with
    -- "Ubuntu, Debian, Fedora, CentOS, SUSE and other glibc-based
    -- distributions", which implies a low floor but does not measure one.
    --
    -- So: report it. If it ever exceeds the glibc in the subos, the symptom is
    -- `version GLIBC_x.yz not found` from inside a dlopen three layers down --
    -- mcpp#352 exactly -- and this line is what makes that diagnosable.
    local floor = __glibc_floor(path.join(wsldir, "libd3d12core.so"))
    io.writefile(path.join(dir, ".wsl-host"),
                 string.format("yes\n%s\n%s\n", wsldir, floor or "unknown"))

    log.info("wsl-gl-host-link → %s (%d host libraries linked, glibc floor %s) ✓",
             wsldir, #names, floor or "unknown")
    if #names == 0 then
        log.warn("no libraries under %s — GL will fall back to llvmpipe", wsldir)
    end
end

function install()
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    os.mkdir(path.join(dir, "lib"))
    __link_wsl(dir)
    return true
end

-- The highest GLIBC_x.y version FILE requires, read from its dynamic symbols.
--
-- `readelf`/`llvm-readelf` may not exist at install time, so this greps the raw
-- bytes for the version strings. Crude and sufficient: the strings are in
-- .gnu.version_r as plain `GLIBC_2.34` text, and the question is only "what is
-- the highest one".
function __glibc_floor(file)
    local out = try {
        function()
            return os.iorun(string.format(
                [[sh -c 'strings %s 2>/dev/null | grep -o "^GLIBC_[0-9.]*" | sort -Vu | tail -1']],
                file))
        end
    }
    if not out then return nil end
    out = out:gsub("%s+$", "")
    return out ~= "" and out or nil
end

function config()
    local dir = pkginfo.install_dir()
    local tag = package.name .. "@" .. pkginfo.version()

    xvm.add(package.name)
    __link_wsl(dir)

    -- Nothing declared on a non-WSL host. W5 in the plan's acceptance table:
    -- this package ships to every machine that installs `graphics`, so "no
    -- effect where it does not apply" is a property to assert, not to assume.
    local state = io.readfile(path.join(dir, ".wsl-host")) or ""
    if not state:find("^yes") then return true end

    -- Into `<subos>/lib`, so the payload's `lib/` is a real, linkable name in
    -- the subos. This alone did NOT make the libraries reachable by the dlopen
    -- that matters: the caller is `libgallium-25.0.7.so`, whose DT_RUNPATH
    -- (`$ORIGIN`) names neither this directory nor `<subos>/lib`.
    -- `graphics.config()` puts this payload's `lib/` on that RUNPATH
    -- (design section 3); this declaration is what the dlopen lands on once
    -- it does, and the sentinel's re-link on a changed host keeps it current.
    sysroot.declare_libs(dir, "lib", tag, pkginfo.version())

    -- Tell mesa which gallium driver to use.
    --
    -- Measured upstream (microsoft/wslg#1332): mesa does not always select
    -- `d3d12` on its own under WSL, because the usual selection path goes
    -- through a DRM device and there is not one. Declared ONLY on a WSL host,
    -- which is the whole point of putting it in a sentinel: adapting to the
    -- host needs no conditional syntax in the consumer, only a package that is
    -- a no-op elsewhere.
    --
    -- ONLY if the driver module is actually there.
    --
    -- This used to force the value unconditionally, on the reasoning that
    -- "`GALLIUM_DRIVER=llvmpipe` remains the escape hatch ... and that escape is
    -- why forcing the value here is safe". **Both halves were wrong**, and an
    -- external report (mcpp-community/mcpp#382) is what showed it.
    --
    -- Wrong half one: mesa 25.0.7.1 shipped no d3d12 driver at all. Not in
    -- `lib/dri/`, and not in libgallium's GALLIUM_DRIVER selector table either --
    -- `strings libgallium-25.0.7.so` gives `iris llvmpipe radeonsi softpipe`.
    -- Forcing a driver that does not exist does not degrade, it hard-fails:
    --
    --   glx: failed to create drisw screen      (exit 255)
    --
    -- and the message names neither this package nor mesa. mesa 25.0.7.2 adds
    -- d3d12, but a sentinel must not assume the version of a dep it declares as a
    -- bare `xim:mesa` -- which is exactly what "whatever mesa this home has" means.
    --
    -- Wrong half two: the escape hatch does not exist. `subos.env` has two ops,
    -- `set` and `prepend` (xlings src/core/subos/manifest.cppm:45-46), and neither
    -- is conditional -- `set` overwrites a value the user exported. Verified in the
    -- report: `export GALLIUM_DRIVER=llvmpipe; mcpp run` still failed. So the
    -- safety argument rested on a capability that was never implemented, and an
    -- `if-unset` op is filed separately (openxlings/xlings#508).
    --
    -- The check reads the SUBOS view, not mesa's payload, and that is deliberate:
    -- `usr/lib/dri` is an `xvm.files` symlink to the ACTIVE mesa, so this asks
    -- "what will actually be loaded" rather than "what some installed payload
    -- contains". mesa is a dep, so it is configured before this runs.
    local dri_d3d12 = path.join(system.subos_sysrootdir(), "usr", "lib", "dri", "d3d12_dri.so")
    if not os.isfile(dri_d3d12) then
        log.warn("wsl-gl-host-link: this is a WSL host, but the active mesa has no "
                 .. "d3d12_dri.so -- NOT forcing GALLIUM_DRIVER=d3d12")
        log.warn("  forcing it would turn a missing driver into "
                 .. "`glx: failed to create drisw screen` (mcpp-community/mcpp#382);")
        log.warn("  GL still works through llvmpipe. For GPU acceleration install "
                 .. "mesa >= 25.0.7.2, which ships the d3d12 driver.")
        return true
    end

    -- `set`, not `prepend`: this is a single value, not a list.
    if type(subos.env) == "function" then
        subos.env{ var = "GALLIUM_DRIVER", op = "set",
                   value = "d3d12", binding = tag }
        log.info("wsl-gl-host-link: GALLIUM_DRIVER=d3d12 (d3d12_dri.so present)")
    end
    return true
end

function uninstall()
    xvm.remove(package.name)
    return true
end
