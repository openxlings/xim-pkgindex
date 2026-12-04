-- Official standalone executables bundle their JavaScript runtime; no Node dependency.
-- Archives are flat: dotenvx on POSIX, dotenvx.exe in the Windows zip.
package = {
    spec = "2",
    name = "dotenvx",
    description = "Load and encrypt environment variables across languages and platforms",
    homepage = "https://dotenvx.com",
    repo = "https://github.com/dotenvx/dotenvx",
    docs = "https://dotenvx.com/docs",
    maintainers = { "dotenvx" },
    licenses = { "BSD-3-Clause" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "cli" },
    keywords = { "dotenv", "environment", "secrets", "encryption" },
    programs = { "dotenvx" },
    xvm_enable = true,
    xpm = {
        linux = {
            source = "https://github.com/dotenvx/dotenvx/releases/download/v${version}/dotenvx-${version}-linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.38.2" },
            ["2.38.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "37d8e26600b707e4ec450b1ab57571159f6ac39be736b04886a0fcc66527a1bb",
                    aarch64 = "cb0bb6e4cf3ff5ae7be8489d91ee14d1db302be20c531bfc4e18e5ff9207be3b",
                },
            },
        },
        macosx = {
            source = "https://github.com/dotenvx/dotenvx/releases/download/v${version}/dotenvx-${version}-darwin-${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.38.2" },
            ["2.38.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "755a9d9e3fb9e9545a08c40d45e9eb45e114d0449a988fca3d13841018a914f2",
                    aarch64 = "ea9e44fb45aa1726a9ef4be13a553070f634a7487f850e0d88bc5bca10332f86",
                },
            },
        },
        windows = {
            source = "https://github.com/dotenvx/dotenvx/releases/download/v${version}/dotenvx-${version}-windows-${arch_alias}.zip",
            ["latest"] = { ref = "2.38.2" },
            ["2.38.2"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "4317710a0776f5943230db4ee01a3c4790681c8b618c011466e29bc508174c35",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

function installed()
    return payload.present({ "dotenvx" }) or payload.present({ "dotenvx.exe" })
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    local windows = archive:lower():match("%.zip$") ~= nil
    local exe = windows and "dotenvx.exe" or "dotenvx"
    if windows then
        payload.unpack{}
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({ "tar", "-xzf", archive, "-C", dir })
        shell.exec({ "chmod", "+x", dir .. "/" .. exe })
    end
    payload.require({ exe })
    return true
end

function config()
    xvm.add("dotenvx", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("dotenvx")
    return true
end
