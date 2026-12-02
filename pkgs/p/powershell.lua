-- Official PowerShell 7.7.0 release archives (upstream hashes.sha256):
-- Linux x64/arm64 and macOS x64/arm64 use the self-contained tar.gz archives;
-- Windows x64/arm64 use the flat ZIP archives containing pwsh.exe.
package = {
    spec = "2",
    name = "powershell",
    description = "Cross-platform automation and configuration management shell",
    homepage = "https://learn.microsoft.com/powershell/",
    authors = {"Microsoft"},
    licenses = {"MIT"},
    repo = "https://github.com/PowerShell/PowerShell",
    docs = "https://learn.microsoft.com/powershell/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"shells", "development", "tools"},
    keywords = {"powershell", "pwsh", "shell", "automation"},
    programs = {"pwsh"},
    xvm_enable = true,

    xpm = {
        linux = {
            source = "https://github.com/PowerShell/PowerShell/releases/download/v${version}/powershell-${version}-linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "7.7.0" },
            ["7.7.0"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "c89d9c682d2c403dfe726f3df948e359675235a5bd6fab535776de69729ca0cb",
                    aarch64 = "e59c89776eaa59790d44b3edd14277435225ab08b6e7603763101b89de83d935",
                },
            },
        },
        macosx = {
            source = "https://github.com/PowerShell/PowerShell/releases/download/v${version}/powershell-${version}-osx-${arch_alias}.tar.gz",
            ["latest"] = { ref = "7.7.0" },
            ["7.7.0"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "61906bf8f407ef5cc263874c904c551d69fbb61d42dbd8f848a461ec47bf68b5",
                    aarch64 = "76449f078f30193fce9cdf6610b77fda14f4224cafcbdf230245ec0dab9ef10d",
                },
            },
        },
        windows = {
            source = "https://github.com/PowerShell/PowerShell/releases/download/v${version}/PowerShell-${version}-win-${arch_alias}.zip",
            ["latest"] = { ref = "7.7.0" },
            ["7.7.0"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "7c74e03b20a75b59715847439d046a6214b1863ee79b187872980f139bb4a05f",
                    aarch64 = "5dc7440cd98f0ba786a44d7db9205df5058474fd4db143caf7171e8375f34f75",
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
import("xim.pkgindex.shell")

local function executable()
    local archive = tostring(pkginfo.install_file() or "")
    if archive:match("%.zip$") then return "pwsh.exe" end
    return "pwsh"
end

local function required_files()
    return { executable(), "pwsh.dll" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then error("powershell: install_file is empty") end

    local dir = pkginfo.install_dir()
    if archive:match("%.zip$") then
        -- The ZIP is a flat Windows payload; payload.unpack uses the system
        -- tar.exe and handles paths safely regardless of PATH order.
        payload.unpack{}
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({ "tar", "-xzf", archive, "-C", dir })
        shell.exec({ "chmod", "+x", dir .. "/pwsh" })
    end

    payload.require(required_files())
    return true
end

function config()
    -- xvm resolves pwsh.exe on Windows and pwsh on POSIX, keeping the public
    -- command name consistent without touching the host PATH or shell profile.
    xvm.add("pwsh", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("pwsh")
    return true
end
