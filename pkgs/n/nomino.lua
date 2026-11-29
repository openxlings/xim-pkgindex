-- Official yaa110/nomino v1.6.4 raw binaries, verified against GitHub asset
-- SHA256 digests. Despite the generic "64bit" names, Linux/Windows are x86_64
-- and macOS is aarch64 only (confirmed from ELF/PE/Mach-O headers).
-- Linux needs libc + libgcc_s; Windows needs app-local vcruntime140.dll.
-- Releases are maintained manually: generic asset names require rechecking
-- their actual architecture before enabling automatic updates.
package = {
    spec = "2",
    name = "nomino",
    description = "Batch rename utility for developers",
    homepage = "https://github.com/yaa110/nomino",
    authors = {"Navid"},
    licenses = {"MIT", "Apache-2.0"},
    repo = "https://github.com/yaa110/nomino",
    docs = "https://github.com/yaa110/nomino/wiki",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "cli"},
    keywords = {"rename", "batch", "regex", "files"},
    programs = {"nomino"},
    xvm_enable = true,
    xpm = {
        linux = {
            deps = { runtime = {"xim:glibc@>=2.39", "xim:gcc-runtime@15.1.0"} },
            source = "https://github.com/yaa110/nomino/releases/download/v${version}/nomino-linux-64bit",
            ["latest"] = { ref = "1.6.4" },
            ["1.6.4"] = {
                sha256 = { x86_64 = "12c89f5c59f35d97f5d686daa5dfe87a852c51468797af7dc61a0b19f9af6976" },
            },
        },
        macosx = {
            source = "https://github.com/yaa110/nomino/releases/download/v${version}/nomino-macos-64bit",
            ["latest"] = { ref = "1.6.4" },
            ["1.6.4"] = {
                sha256 = { aarch64 = "e67257bb8877ddb079269016ca5161d6a09dd74d9ef239dc319b1b3a350b05fb" },
            },
        },
        windows = {
            deps = { runtime = {"xim:vcruntime"} },
            source = "https://github.com/yaa110/nomino/releases/download/v${version}/nomino-windows-64bit.exe",
            ["latest"] = { ref = "1.6.4" },
            ["1.6.4"] = {
                sha256 = { x86_64 = "ea77b987adb4d802983ed73ada32e026cf92f8dfde23a35e2cc547e622b283b8" },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")

local function runtime_files()
    local crt = pkginfo.dep_install_dir("xim:vcruntime")
    return crt and fs.files(crt .. "/bin") or {}
end

function installed()
    local dir = pkginfo.install_dir()
    if os.isfile(dir .. "/nomino.exe") then
        local dlls = runtime_files()
        if #dlls == 0 then return false end
        for _, dll in ipairs(dlls) do
            local name = dll:gsub("\\", "/"):match("([^/]+)$")
            if not os.isfile(dir .. "/" .. name) then return false end
        end
        return true
    end
    return os.isfile(dir .. "/nomino")
end

function install()
    local src = pkginfo.install_file()
    local dir = pkginfo.install_dir()
    local windows = tostring(src):lower():match("%.exe$") ~= nil
    local target = dir .. (windows and "/nomino.exe" or "/nomino")
    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(src, target)
    if windows then
        local dlls = runtime_files()
        assert(#dlls > 0, "nomino: xim:vcruntime DLL inventory is missing")
        for _, dll in ipairs(dlls) do
            os.cp(dll, dir)
        end
    else
        system.exec(string.format('chmod +x "%s"', target))
    end
    if not installed() then
        error("nomino: executable or runtime DLL missing in " .. dir)
    end
    return true
end

function config()
    xvm.add("nomino", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("nomino")
    return true
end
