-- Full upstream CLI binaries, verified against v2.2.2/checksums.txt.
-- Windows ARM64 is not published; nolocal/web flavors are intentionally excluded.
package = {
    spec = "2",
    name = "fscan",
    description = "Comprehensive intranet security and vulnerability scanning CLI",
    homepage = "https://github.com/shadow1ng/fscan",
    repo = "https://github.com/shadow1ng/fscan",
    docs = "https://github.com/shadow1ng/fscan#readme",
    authors = { "shadow1ng" },
    licenses = { "MIT" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "security", "network", "tools" },
    keywords = { "fscan", "security", "scanner", "cli" },
    programs = { "fscan" },
    xvm_enable = true,
    xpm = {
        linux = {
            source = "https://github.com/shadow1ng/fscan/releases/download/v${version}/fscan_${version}_linux_${arch_alias}",
            ["latest"] = { ref = "2.2.2" },
            ["2.2.2"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e5c645434b4fb3b9bfa8d7402e2e6e80189c9ec9533ebdc8620aaace686cd84c",
                    aarch64 = "cfa5a78adc0b310811af11c0b9bdaaeda0d8443d271ad2c0b28b8b52064eb9fe",
                },
            },
        },
        macosx = {
            source = "https://github.com/shadow1ng/fscan/releases/download/v${version}/fscan_${version}_mac_${arch_alias}",
            ["latest"] = { ref = "2.2.2" },
            ["2.2.2"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "674c6ead70c92bdbb18133eb1e58fde6c172c52d112c30a35dc73539cc38962d",
                    aarch64 = "eca58aa1c1fe7fc43e48478a907be40f1b8627c39674a0365c2aa67b83377418",
                },
            },
        },
        windows = {
            source = "https://github.com/shadow1ng/fscan/releases/download/v${version}/fscan_${version}_windows_${arch_alias}.exe",
            ["latest"] = { ref = "2.2.2" },
            ["2.2.2"] = {
                arch_alias = { x86_64 = "x64" },
                sha256 = {
                    x86_64 = "34973a25a3d67077fccd687a46bf6ad737ecac7ea6133a5993915901f193114a",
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

local function required_files()
    return { os.getenv("OS") == "Windows_NT" and "fscan.exe" or "fscan" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local source = pkginfo.install_file()
    if not source or not os.isfile(source) then
        error("fscan: missing upstream executable: " .. tostring(source))
    end
    local dir = pkginfo.install_dir()
    local exe = required_files()[1]
    fs.mkdir_p(dir)
    os.cp(source, dir .. "/" .. exe)
    if exe == "fscan" then
        shell.exec({ "chmod", "+x", dir .. "/" .. exe })
    end
    payload.require(required_files())
    return true
end

function config()
    xvm.add("fscan", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("fscan")
    return true
end
