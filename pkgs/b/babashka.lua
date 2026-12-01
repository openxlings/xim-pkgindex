-- Official v1.13.230 archives contain only bb (or bb.exe); extract every entry
-- so upstream support/license files are retained if added in later releases.
-- linux-amd64-static is fully static. Despite its name, linux-aarch64-static
-- is glibc-dynamic: libdl.so.2, libpthread.so.0, libc.so.6 and
-- ld-linux-aarch64.so.1. Dependencies resolve per OS, so Linux declares glibc.
-- Windows imports the Visual C++ runtime; copy the declared provider's DLL
-- set app-local, following xim:vcruntime's consumer contract.
-- Upstream provides no native Windows ARM64 archive.
package = {
    spec = "2",
    name = "babashka",
    description = "Native, fast-starting Clojure interpreter for scripting",
    homepage = "https://babashka.org",
    authors = {"Michiel Borkent", "Babashka contributors"},
    licenses = {"EPL-1.0"},
    repo = "https://github.com/babashka/babashka",
    docs = "https://book.babashka.org",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "cli", "language"},
    keywords = {"babashka", "bb", "clojure", "scripting", "interpreter"},
    programs = {"bb"},
    xvm_enable = true,
    ci = { mirror = true },

    -- GLOBAL only: no CN mirror has been verified.
    extensions = {
        autoupdate = {
            source = "https://github.com/babashka/babashka/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/babashka/babashka/releases/download/${tag}/babashka-${version}-linux-amd64-static.tar.gz",
                        aarch64 = "https://github.com/babashka/babashka/releases/download/${tag}/babashka-${version}-linux-aarch64-static.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/babashka/babashka/releases/download/${tag}/babashka-${version}-macos-amd64.tar.gz",
                        aarch64 = "https://github.com/babashka/babashka/releases/download/${tag}/babashka-${version}-macos-aarch64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/babashka/babashka/releases/download/${tag}/babashka-${version}-windows-amd64.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            deps = { runtime = { "xim:glibc@>=2.39" } },
            source = "https://github.com/babashka/babashka/releases/download/v${version}/babashka-${version}-linux-${arch_alias}-static.tar.gz",
            ["latest"] = { ref = "1.13.230" },
            ["1.13.230"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "aarch64" },
                sha256 = {
                    x86_64 = "ffa98e905c75b6b13eb0b644b778219205180569bfe6004a3e35c3a9798a145d",
                    aarch64 = "d3935b08e8e2e81d1dd56be0ad72715cf1ebcd01cae6f8a6c909b5e4faa23884",
                },
            },
        },
        macosx = {
            source = "https://github.com/babashka/babashka/releases/download/v${version}/babashka-${version}-macos-${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.13.230" },
            ["1.13.230"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "aarch64" },
                sha256 = {
                    x86_64 = "b4b6b4e78f90a507fb660e0ed2d3e65bdab68ba20ad0151330f48fa32c4c1f49",
                    aarch64 = "3adcd97eeb3ebe324cf3a0be6d969a5626a14783596d3cad911b2f4b95809cea",
                },
            },
        },
        windows = {
            deps = { runtime = { "xim:vcruntime" } },
            source = "https://github.com/babashka/babashka/releases/download/v${version}/babashka-${version}-windows-${arch_alias}.zip",
            ["latest"] = { ref = "1.13.230" },
            ["1.13.230"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "e49f1992a3d4e73e46f2245707decb02163ce07a84b48f64bbd3c5a9ba6b5fb8",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.winpath")

local function runtime_dlls()
    local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
        "babashka: xim:vcruntime payload directory is unavailable")
    local dlls = fs.files(crt .. "/bin")
    assert(dlls and #dlls > 0, "babashka: no provider DLLs in " .. crt .. "/bin")
    return dlls
end

local function required_files(is_win)
    local files = { is_win and "bb.exe" or "bb" }
    if is_win then
        for _, dll in ipairs(runtime_dlls()) do
            files[#files + 1] = assert(dll:match("([^/\\]+)$"))
        end
    end
    return files
end

function installed()
    if payload.present({ "bb" }) then return true end
    if not payload.present({ "bb.exe" }) then return false end
    return payload.present(required_files(true))
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" or not os.isfile(archive) then
        error("babashka: archive not found: " .. archive)
    end
    local is_win = archive:match("%.zip$") ~= nil
    local dir = pkginfo.install_dir()
    if is_win then
        payload.unpack()
        for _, dll in ipairs(runtime_dlls()) do
            assert(os.isfile(dll), "babashka: missing provider DLL: " .. dll)
            os.cp(dll, dir)
        end
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
        system.exec(string.format('chmod +x "%s/bb"', dir))
    end
    payload.require(required_files(is_win))
    return true
end

function config()
    xvm.add("babashka", { type = "group" })
    xvm.add("bb", { bindir = pkginfo.install_dir(), binding = "babashka@" .. pkginfo.version() })
    return true
end

function uninstall()
    xvm.remove("bb")
    xvm.remove("babashka")
    return true
end
