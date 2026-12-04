-- Upstream raw binaries; Windows ARM64 needs an ARM64 VCRUNTIME140.dll,
-- which xim:vcruntime does not yet provide, so it is not advertised here.
package = {
    spec = "2",
    name = "sshs",
    description = "Terminal user interface for browsing SSH configuration and connecting to hosts",
    homepage = "https://github.com/quantumsheep/sshs",
    repo = "https://github.com/quantumsheep/sshs",
    authors = {"quantumsheep"},
    maintainers = {"quantumsheep"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"terminal", "tools"},
    keywords = {"ssh", "sshs", "tui"},
    programs = {"sshs"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/quantumsheep/sshs/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/quantumsheep/sshs/releases/download/${tag}/sshs-linux-amd64-musl",
                        aarch64 = "https://github.com/quantumsheep/sshs/releases/download/${tag}/sshs-linux-arm64",
                    },
                    macosx = {
                        x86_64 = "https://github.com/quantumsheep/sshs/releases/download/${tag}/sshs-darwin-amd64",
                        aarch64 = "https://github.com/quantumsheep/sshs/releases/download/${tag}/sshs-darwin-arm64",
                    },
                    windows = {
                        x86_64 = "https://github.com/quantumsheep/sshs/releases/download/${tag}/sshs-windows-amd64.exe",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            -- ARM64 is GNU ELF: libgcc_s.so.1 and libc.so.6 (GLIBC_2.39).
            -- xlings resolves these exports and patches the ELF loader/RPATH.
            deps = { runtime = {"xim:glibc@>=2.39", "xim:gcc-runtime@15.1.0"} },
            source = "https://github.com/quantumsheep/sshs/releases/download/${version}/sshs-linux-${arch_alias}",
            ["latest"] = { ref = "4.8.0" },
            ["4.8.0"] = {
                arch_alias = { x86_64 = "amd64-musl", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "ce43f8180f11b7441641b40c4137f68b6a6c56fd814b8210c85953199c84c276",
                    aarch64 = "5a9f1b2e832406f26966dc6c62a6367d509978d76a568be5a40d643c9340f1f8",
                },
            },
        },
        macosx = {
            source = "https://github.com/quantumsheep/sshs/releases/download/${version}/sshs-darwin-${arch_alias}",
            ["latest"] = { ref = "4.8.0" },
            ["4.8.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "50f7a43ccfca8f1d1ac8bc4d37bffbd5984ab5f03436572b31f4216e177ff13f",
                    aarch64 = "457c41e2965807c64aaaf96fac4d8393fb3761b697f6c339bd21450835f22e05",
                },
            },
        },
        windows = {
            deps = { runtime = {"xim:vcruntime"} },
            source = "https://github.com/quantumsheep/sshs/releases/download/${version}/sshs-windows-amd64.exe",
            ["latest"] = { ref = "4.8.0" },
            ["4.8.0"] = {
                sha256 = { x86_64 = "4e249f479adee078b411dab9f5455d0bfa24476c5f1a9e95c3627fb36af701e7" },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.selfcontain")

local function required_files()
    if os.isfile(pkginfo.install_dir() .. "/bin/sshs.exe") then
        local files = {"bin/sshs.exe"}
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"), "sshs: vcruntime dependency is missing")
        local dlls = fs.files(crt .. "/bin") or {}
        assert(#dlls > 0, "sshs: vcruntime dependency contains no DLLs")
        for _, dll in ipairs(dlls) do
            files[#files + 1] = "bin/" .. dll:gsub("\\", "/"):match("([^/]+)$")
        end
        return files
    end
    return {"bin/sshs"}
end

function installed()
    return payload.present(required_files())
end

function install()
    local source = pkginfo.install_file()
    local windows = source:lower():match("%.exe$") ~= nil
    local dir = pkginfo.install_dir()
    local executable = windows and "sshs.exe" or "sshs"
    fs.mkdir_p(dir .. "/bin")
    os.mv(source, dir .. "/bin/" .. executable)
    if windows then
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"), "sshs: vcruntime dependency is missing")
        for _, dll in ipairs(fs.files(crt .. "/bin") or {}) do
            os.cp(dll, dir .. "/bin")
        end
    else
        system.exec(string.format([[chmod +x "%s"]], dir .. "/bin/" .. executable))
    end
    payload.require(required_files())
    if source:find("sshs-linux-arm64", 1, true) then
        if type(selfcontain.seal) ~= "function" or not selfcontain.seal(dir, {"bin"}) then
            error("sshs: runtime sealing is unavailable; run xlings self update")
        end
    end
    return true
end

function config()
    xvm.add("sshs", { bindir = pkginfo.install_dir() .. "/bin" })
    return true
end

function uninstall()
    xvm.remove("sshs")
    return true
end
