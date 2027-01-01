package = {
    spec = "3",
    homepage = "https://www.sqlite.org",
    name = "sqlite",
    description = "Self-contained, serverless, zero-configuration SQL database engine (libsqlite3 + sqlite3 CLI)",
    maintainers = {"D. Richard Hipp"},
    licenses = {"blessing"},
    repo = "https://www.sqlite.org/src",
    docs = "https://www.sqlite.org/docs.html",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"library", "database"},
    keywords = {"sqlite", "sql", "database", "lib"},
    programs = {"sqlite3"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/sqlite/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/xlings-res/sqlite/releases/download/${version}/sqlite-${version}-linux-x86_64.tar.gz",
                            aarch64 = "https://github.com/xlings-res/sqlite/releases/download/${version}/sqlite-${version}-linux-aarch64.tar.gz",
                        },
                        openkal = "https://github.com/xlings-res/sqlite/releases/download/${version}/sqlite-${version}.okb",
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            x86_64 = "https://gitcode.com/xlings-res/sqlite/releases/download/${version}/sqlite-${version}-linux-x86_64.tar.gz",
                            aarch64 = "https://gitcode.com/xlings-res/sqlite/releases/download/${version}/sqlite-${version}-linux-aarch64.tar.gz",
                        },
                        openkal = "https://gitcode.com/xlings-res/sqlite/releases/download/${version}/sqlite-${version}.okb",
                    },
                    required = true,
                },
            },
            verify = "sha256-sidecar",
            divergence = "platform",
        },
    },

    xpm = {
        linux = {
            strip = 1,
            -- BUILT, not repacked, and that is the exception rather than the
            -- rule here. Upstream does publish a Linux x86_64 binary for this
            -- version -- sqlite-tools-linux-x64-3530400.zip -- and it contains
            -- sqlite3, sqldiff, sqlite3_analyzer and sqlite3_rsync: four CLI
            -- executables and no libsqlite3.so. libsoup links
            -- `libsqlite3.so.0`, which is precisely the half upstream's binary
            -- archive does not carry.
            --
            -- Built from the autoconf amalgamation with --disable-readline
            -- (readline is not in the index; the CLI works without line
            -- editing).
            -- libz is not obvious and was not guessed: the autoconf
            -- amalgamation links zlib when it finds one, so the built
            -- libsqlite3.so.0 names libz.so.1 in its DT_NEEDED.
            deps = {
                "xim:glibc@>=2.38",
                "xim:zlib@>=1.3",
            },
            exports = {
                runtime = { libdirs = { "lib" } },
            },
            ["latest"] = { ref = "3.53.4" },
            ["3.53.4"] = {

                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/sqlite/releases/download/3.53.4/sqlite-3.53.4-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/sqlite/releases/download/3.53.4/sqlite-3.53.4-linux-x86_64.tar.gz",
                    },
                    sha256 = "f4f6fe756174986f0982010b756838b1b8cae362d0cb173e73d2748480614abb",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/sqlite/releases/download/3.53.4/sqlite-3.53.4-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/sqlite/releases/download/3.53.4/sqlite-3.53.4-linux-aarch64.tar.gz",
                    },
                    sha256 = "6d754b5cafad612de7af1961c832f1e58acf27e9af4759d6027308add40408e8",
                },
            },
        },
        -- The command line alone, as an image (tools/res/build.sh, `sqlite-tools`); the library is Linux's.
        openkal = {
            deps = { runner = "xim:okrun@>=0.10.0" },
            ["latest"] = { ref = "3.53.4" },
            ["3.53.4"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/sqlite/releases/download/3.53.4/sqlite-3.53.4.okb",
                    CN     = "https://gitcode.com/xlings-res/sqlite/releases/download/3.53.4/sqlite-3.53.4.okb",
                },
                sha256 = { x86_64 = "dfeafe803eb0a2e516aff4b6ef18bec28b65326a40a874238849a119033ec67c", aarch64 = "dfeafe803eb0a2e516aff4b6ef18bec28b65326a40a874238849a119033ec67c" },
            },
        },
        macosx  = { inherits = "openkal", deps = {"xim:okrun@>=0.10.0"} },
        windows = { inherits = "openkal", deps = {"xim:okrun@>=0.10.0"} },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.libxpkg.path")
import("xim.pkgindex.sysroot")
import("xim.pkgindex.selfcontain")

-- The library is built for Linux alone: every other platform takes the image, and its download is the payload, under
-- its released name (xpkg 5.2).
local function is_image() return pkginfo.platform() ~= "linux" end

function install()
    if is_image() then return true end

    selfcontain.seal(pkginfo.install_dir())
    sysroot.relocate_pkgconfig(pkginfo.install_dir(), "lib/pkgconfig")
    return true
end

function config()
    if is_image() then
        xvm.add("sqlite3", { file = "sqlite-" .. pkginfo.version() .. ".okb", format = "ok" })
        return true
    end
    local idir = pkginfo.install_dir()
    local binding = package.name .. "@" .. pkginfo.version()

    xvm.add(package.name)
    xvm.add("sqlite3", { bindir = path.join(idir, "bin") })


    sysroot.declare_libs(idir, "lib", binding, pkginfo.version())

    if not sysroot.declare_headers_tree(idir, "include", "usr/include", binding) then
        sysroot.install_headers_tree(
            path.join(idir, "include"),
            path.join(system.subos_sysrootdir(), "usr", "include"))
    end

    sysroot.declare_pkgconfig(idir, "lib/pkgconfig", binding)
    return true
end

function uninstall()
    xvm.remove("sqlite3")
    if not is_image() then xvm.remove(package.name) end
    return true
end
