-- One coordinate, two uses: the declared build dependency below and the
-- lookup in config(). They must agree on the version: a client before libxpkg
-- 0.0.76 answers a name-only lookup in config() with nothing (the installer's
-- build-dependency environment surrounds install() only), and an exact
-- coordinate resolves on every client (xim-pkgindex#2097; graphics.lua does
-- the same).
local PATCHELF = "xim:patchelf@0.18.0"
local PATCHELF_NAME, PATCHELF_VERSION = PATCHELF:match("^(.+)@([^@]+)$")

package = {
    spec = "2",

    homepage = "https://gitlab.freedesktop.org/glvnd/libglvnd",
    name = "libglvnd",
    description = "The GL Vendor-Neutral Dispatch library",

    authors = {"NVIDIA Corporation", "libglvnd contributors"},
    licenses = {"MIT"},
    repo = "https://gitlab.freedesktop.org/glvnd/libglvnd",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"graphics", "lib"},
    keywords = {"libglvnd", "graphics", "gl"},

    xpm = {
        linux = {
            -- Separated shape, not the array-plus-`build` mixed one: every
            -- client before libxpkg 0.0.52 takes the array branch on a mixed
            -- table and drops `build` silently. See tests/test_deps_shape.py.
            deps = {
                runtime = { "xim:libX11@>=1.8", "xim:libXext@>=1.3", "xim:glibc" },
                -- config() rewrites libGLX.so.0's RPATH so glvnd's vendor
                -- dlopen can reach the vendor directory. patchelf is the only
                -- way to do that to an already-built payload.
                build = { PATCHELF },
            },
            -- elfpatch reads this from each dependency and writes the consumer's
            -- RPATH, which is what makes the stack resolve without anyone
            -- setting LD_LIBRARY_PATH. Same mechanism `gcc-runtime` uses.
            exports = {
                runtime = { libdirs = { "lib" } },
            },
            ["latest"] = { ref = "1.7.0.1" },
            -- Same upstream artifact as 1.7.0, new version key.
            --
            -- The GLX vendor wiring lives in config(), and config() only runs
            -- when the package installs. A home that already has 1.7.0 would
            -- keep a libGLX.so.0 that cannot reach any vendor, with nothing to
            -- say so -- the fix would ship and those users would never get it.
            -- A new key under the same artifact makes every consumer's `>=1.7`
            -- lower bound pull it, so the hook re-runs. The fontconfig
            -- 2.15.0.1 pattern; the payload bytes and sha256 are unchanged.
            ["1.7.0.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/libglvnd/releases/download/1.7.0/libglvnd-1.7.0-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/libglvnd/releases/download/1.7.0/libglvnd-1.7.0-linux-x86_64.tar.gz",
                    },
                    sha256 = "07366016ef25ec20436df65bf94f0dee758d41ec34d0723056690d5c899bf8c8",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/libglvnd/releases/download/1.7.0/libglvnd-1.7.0-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/libglvnd/releases/download/1.7.0/libglvnd-1.7.0-linux-aarch64.tar.gz",
                    },
                    sha256 = "4e629e6344ad6075df269ee2748c7ab5e6c5ad26053cb04dd95bab0fc6d1c9c6",
                },
                -- 1: config() resolves patchelf by its declared coordinate and
                -- runs it through system.run (xim-pkgindex#2097).
                revision = 1,
            },
            ["1.7.0"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/libglvnd/releases/download/1.7.0/libglvnd-1.7.0-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/libglvnd/releases/download/1.7.0/libglvnd-1.7.0-linux-x86_64.tar.gz",
                    },
                    sha256 = "07366016ef25ec20436df65bf94f0dee758d41ec34d0723056690d5c899bf8c8",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/libglvnd/releases/download/1.7.0/libglvnd-1.7.0-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/libglvnd/releases/download/1.7.0/libglvnd-1.7.0-linux-aarch64.tar.gz",
                    },
                    sha256 = "4e629e6344ad6075df269ee2748c7ab5e6c5ad26053cb04dd95bab0fc6d1c9c6",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.libxpkg.log")
import("xim.libxpkg.fs")
import("xim.pkgindex.sysroot")
import("xim.pkgindex.selfcontain")
import("xim.pkgindex.graphics")

-- Single-quote for `sh -c`. Same helper shape as gcc.lua's: the paths here are
-- ours, but a store path containing a quote would turn a command into
-- something unparseable, and `$ORIGIN` must survive the shell verbatim.
function __shq(s)
    return "'" .. tostring(s):gsub("'", "'\\''") .. "'"
end

-- Give libGLX.so.0 a search path that reaches the GLX vendor libraries.
--
-- glvnd builds `libGLX_<vendor>.so.0` and dlopens it BY NAME -- there is no
-- GLX equivalent of `egl_vendor.d`, no directory variable, nothing but the
-- SONAME (measured: this payload's libGLX.so.0 contains `libGLX_%s.so.0` and
-- `__GLX_VENDOR_LIBRARY_NAME`, which selects a NAME, never a path). glibc
-- serves that dlopen from the CALLING object's own search path, and the
-- calling object is this file. So the reachability has to live here.
--
-- It used to live on the CONSUMER instead, via DT_RPATH searched transitively
-- up the load chain -- which works, and which every probe in
-- `tools/res/graphics/` bought with `-Wl,--disable-new-dtags`. Real build
-- systems emit DT_RUNPATH (the default), DT_RUNPATH is not transitive, and
-- the whole thing collapses: openxlings/xlings#525, where mcpp's imgui
-- template got `GLX: No GLXFBConfigs returned` on a host whose own glxinfo
-- was fine. A contract no consumer can be expected to honour is not a
-- contract.
--
-- `$ORIGIN`, so the entry survives a home that moves and serves every subos
-- in the home. DT_RPATH (--force-rpath) rather than DT_RUNPATH: it is also
-- searched for the vendor's OWN dependencies, which is what the interposers
-- in nvidia-gl-host-link rely on.
--
-- APPEND. selfcontain.seal() already stamped this payload's closure onto the
-- library in install(); replacing that is how a payload loses its own libs.
function __wire_glx_vendor_search_path()
    local dispatch = path.join(pkginfo.install_dir(), "lib", "libGLX.so.0")
    if not os.isfile(dispatch) then
        log.warn("no lib/libGLX.so.0 in this payload; GLX vendor lookup is "
                 .. "left as upstream shipped it")
        return false
    end

    -- The directory the vendors get wired into. Created here so the RPATH
    -- entry names something that exists even before `graphics` populates it;
    -- ld.so skips a missing directory silently, and "silently" is the whole
    -- problem being fixed.
    fs.mkdir_p(path.join(pkginfo.install_dir(), graphics.GLX_VENDOR_SUBDIR))

    -- An ABSOLUTE payload path, not `$ORIGIN/glx-vendor`.
    --
    -- `$ORIGIN` was the first implementation and it is wrong here. glibc
    -- expands it against the directory the object was OPENED from, not the
    -- realpath of the file: this payload is reached through the subos farm
    -- symlink `<subos>/lib/libGLX.so.0`, so `$ORIGIN` became `<subos>/lib` and
    -- the loader looked in `<subos>/lib/glx-vendor`, which nothing creates.
    --
    -- Measured with LD_DEBUG=libs on a real NVIDIA host:
    --
    --   search path=<subos>/lib/glx-vendor   (RPATH from file <subos>/lib/libGLX.so.0)
    --
    -- The mechanism was working; it was pointed one directory-tree away from
    -- the vendors. An absolute payload path is immune to which symlink the
    -- object was reached through, and it is subos-independent for the same
    -- reason -- every subos's farm entry points at this one file, whose RPATH
    -- names this one directory. Consistent with the rest of this RPATH, which
    -- elfpatch already fills with absolute per-home payload paths.
    local want = path.join(pkginfo.install_dir(), graphics.GLX_VENDOR_SUBDIR)

    -- --print-rpath prints DT_RUNPATH too, so this reads whatever tag is
    -- actually there.
    -- patchelf by ABSOLUTE PATH, from the build dependency declared above: it
    -- is placed in the store, not on PATH, and the host's own patchelf is not
    -- this package's to use. Asked for by the declared coordinate WITH its
    -- version, which resolves in config() on every client (xim-pkgindex#2097:
    -- the name-only forms answered nil there and printed `dep_install_dir`
    -- errors, and the rewrite happened only where the host had a patchelf).
    local bd = pkginfo.build_dep(PATCHELF_NAME, PATCHELF_VERSION)
    if not (bd and bd.bin and os.isfile(path.join(bd.bin, "patchelf"))) then
        log.error("%s is not in this home's store; `xlings install %s "
                  .. "--reconfig` installs it and wires libGLX.so.0's vendor "
                  .. "search path", PATCHELF, package.name)
        return false
    end
    local pe = path.join(bd.bin, "patchelf")

    -- Through system.run, not os.iorun/os.exec: "" is the only signal that the
    -- tool did not run, and the sandbox a released client gives a hook has no
    -- os.exec (measured 2026-12-10; graphics.wire_host_bridge).
    local current = system.run(string.format(
        [["%s" --print-rpath "%s"]], pe, dispatch)).out
    current = current and current:gsub("%s+$", "") or ""

    if current:find(want, 1, true) then return true end

    -- Rebuild rather than append. A first implementation put the literal
    -- through `string.format("%q")` into `os.exec` -- Lua quoting, not shell
    -- quoting -- so the shell expanded `$ORIGIN` as an unset variable and the
    -- tag came out as a bare `/glx-vendor`: an absolute path that exists
    -- nowhere. Measured on a real install. Appending on top of that would
    -- leave the corpse in place forever, so any entry whose last component is
    -- `glx-vendor` is dropped first and the correct one added once. This also
    -- makes the hook idempotent across re-installs.
    local kept = {}
    for entry in (current .. ":"):gmatch("([^:]*):") do
        if entry ~= "" and not entry:match("/glx%-vendor$") then
            table.insert(kept, entry)
        end
    end
    table.insert(kept, want)
    local merged = table.concat(kept, ":")

    -- SINGLE quotes. `$ORIGIN` must reach patchelf literally, and the command
    -- goes through a shell. `__shq` handles a path containing a quote, which
    -- would otherwise turn the command into something unparseable. The exit
    -- status is not consulted: the read-back below is the gate.
    -- exec-quoting-ok: the two paths go through __shq
    system.run(string.format([["%s" --force-rpath --set-rpath %s %s]],
                             pe, __shq(merged), __shq(dispatch)))

    -- Assert the result, do not assume it. patchelf may be absent, and a
    -- skipped rewrite here is indistinguishable from a working one until a GL
    -- program fails two layers away with a message about FBConfigs.
    local after = system.run(string.format(
        [["%s" --print-rpath "%s"]], pe, dispatch)).out
    if not (after and after:find(want, 1, true)) then
        log.error("failed to add %s to libGLX.so.0's RPATH (patchelf at %s "
                  .. "did not run or refused). GLX programs would find no vendor and "
                  .. "render on llvmpipe.", want, pe)
        return false
    end
    log.info("GLX vendor search path: %s", want)
    return true
end

function install()
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    os.mv("libglvnd-1.7.0", dir)

    -- Stamp this payload's own dependency closure onto its libraries, so
    -- they resolve from our payloads and not from the host's ld.so.cache.
    selfcontain.seal(pkginfo.install_dir())

    -- This payload's .pc files were never published; see
    -- sysroot.declare_pkgconfig. Relocate here, declare in config().
    sysroot.relocate_pkgconfig(pkginfo.install_dir(), "lib/pkgconfig")
    return true
end

function config()
    local binding = package.name .. "@" .. pkginfo.version()

    xvm.add(package.name)

    -- Before declare_libs: that publishes `lib/` into the subos, and the
    -- vendor directory must already exist as a directory when it does rather
    -- than appearing underneath it afterwards.
    if not __wire_glx_vendor_search_path() then return false end

    sysroot.declare_libs(pkginfo.install_dir(), "lib", binding, pkginfo.version())

    -- Headers into the subos sysroot, so a compiler in this subos can build
    -- against this package, not only run it. Declared rather than copied, so
    -- xlings removes them with the package.
    --
    -- _tree, not declare_headers: eight packages in this stack contribute to
    -- one `X11/`, and declaring that directory places it as a single asset --
    -- rename(2) over the sysroot's copy, so the last install wins and the
    -- other seven vanish. See libs/sysroot.lua for why neither of the
    -- non-recursive helpers can express a shared namespace.
    if not sysroot.declare_headers_tree(pkginfo.install_dir(), "include",
                                        "usr/include", binding) then
        sysroot.install_headers_tree(
            path.join(pkginfo.install_dir(), "include"),
            path.join(system.subos_sysrootdir(), "usr", "include"))
    end
    sysroot.declare_pkgconfig(pkginfo.install_dir(), "lib/pkgconfig", binding)

    return true
end

function uninstall()
    xvm.remove(package.name)
    return true
end
