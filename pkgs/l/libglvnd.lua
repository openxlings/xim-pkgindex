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
                -- 2: libGLX.so.0 reaches the vendor directory through its own
                -- DT_RUNPATH, written in process (elf.edit); a host vendor is
                -- served by the runtime loader's cache (xlings 2026.12.18.1).
                -- floor: an r0 install was patched only on a host that had a patchelf.
                revision = 2,
                floor = 1,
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
import("xim.libxpkg.elf")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.libxpkg.log")
import("xim.libxpkg.fs")
import("xim.pkgindex.sysroot")
import("xim.pkgindex.selfcontain")
import("xim.pkgindex.graphics")

-- Give libGLX.so.0 a search path that reaches the GLX vendor libraries.
--
-- glvnd builds `libGLX_<vendor>.so.0` and dlopens it BY NAME -- there is no
-- GLX equivalent of `egl_vendor.d`, no directory variable, nothing but the
-- SONAME. glibc serves that dlopen from the CALLING object's own search path
-- (this file), then from the runtime loader's cache. Our vendor's directory
-- goes in the first; a host vendor is in the second (exports.runtime.host_libdirs
-- of the host link package). Neither is on a consumer, whose build system
-- writes DT_RUNPATH (openxlings/xlings#525).
function __wire_glx_vendor_search_path()
    local dispatch = path.join(pkginfo.install_dir(), "lib", "libGLX.so.0")
    if not os.isfile(dispatch) then
        log.warn("no lib/libGLX.so.0 in this payload; GLX vendor lookup is "
                 .. "left as upstream shipped it")
        return false
    end

    -- The directory the vendors get wired into. Created here so the entry
    -- names something that exists even before `graphics` populates it.
    fs.mkdir_p(path.join(pkginfo.install_dir(), graphics.GLX_VENDOR_SUBDIR))

    -- An ABSOLUTE payload path, not `$ORIGIN/glx-vendor`: glibc expands
    -- `$ORIGIN` against the directory the object was opened from, and this
    -- payload is reached through the SubOS's `<subos>/lib/libGLX.so.0` link.
    local want = path.join(pkginfo.install_dir(), graphics.GLX_VENDOR_SUBDIR)

    -- DT_RUNPATH, added to what elfpatch wrote: glvnd dlopens a vendor by bare
    -- name from libGLX.so.0, so its own search path is the one consulted. Our
    -- vendor (Mesa) is found there; a host vendor (NVIDIA) is served by the
    -- runtime loader's cache, after it (xlings design 2026-12-18 D168). Not
    -- DT_RPATH: that one is followed by everything the vendor loads below it.
    -- In process, through the host's ELF writer (libxpkg 0.0.73); a payload a
    -- client before 2026.12.18.1 configured carries DT_RPATH, rewritten here.
    local ok, err = pcall(elf.edit, dispatch, { rpath = { add = want } })
    local after = ok and elf.read(dispatch) or {}
    local runpath = after.runpath
    if type(runpath) == "table" then runpath = table.concat(runpath, ":") end
    if not (runpath and runpath:find(want, 1, true)) then
        log.error("failed to add %s to libGLX.so.0's DT_RUNPATH (%s). GLX "
                  .. "programs would find no vendor of ours and render on "
                  .. "llvmpipe.", want, ok and "not written" or tostring(err))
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
