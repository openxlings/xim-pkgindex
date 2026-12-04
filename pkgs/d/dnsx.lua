-- dnsx: official flat zip payloads verified against v1.3.1_checksums.txt
-- and GitHub asset digests. Linux binaries are static; Windows ARM64 is not
-- published. Installation configures no resolvers, credentials, or services.
package = {
    spec = "2",
    name = "dnsx",
    description = "Fast and multi-purpose DNS toolkit",
    homepage = "https://docs.projectdiscovery.io/tools/dnsx/",
    authors = {"ProjectDiscovery"},
    maintainers = {"projectdiscovery"},
    licenses = {"MIT"},
    repo = "https://github.com/projectdiscovery/dnsx",
    docs = "https://docs.projectdiscovery.io/tools/dnsx/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"dns", "network", "cli", "tools"},
    keywords = {"dnsx", "dns", "resolver", "go"},
    programs = {"dnsx"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/projectdiscovery/dnsx/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/projectdiscovery/dnsx/releases/download/${tag}/dnsx_${version}_linux_amd64.zip",
                            aarch64 = "https://github.com/projectdiscovery/dnsx/releases/download/${tag}/dnsx_${version}_linux_arm64.zip",
                        },
                        macosx = {
                            x86_64 = "https://github.com/projectdiscovery/dnsx/releases/download/${tag}/dnsx_${version}_macOS_amd64.zip",
                            aarch64 = "https://github.com/projectdiscovery/dnsx/releases/download/${tag}/dnsx_${version}_macOS_arm64.zip",
                        },
                        windows = {
                            x86_64 = "https://github.com/projectdiscovery/dnsx/releases/download/${tag}/dnsx_${version}_windows_amd64.zip",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/projectdiscovery/dnsx/releases/download/v${version}/dnsx_${version}_linux_${arch_alias}.zip",
            ["latest"] = { ref = "1.3.1" },
            ["1.3.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "438b964653056dd51dcfe614b1a16f8bced3cc48a1d27bc07cc6fdf2ef2a9533",
                    aarch64 = "dd657dd1ccee5e137eca2dbad0e97dbd067555f744adb97efcda774f1b2fbde1",
                },
            },
        },
        macosx = {
            source = "https://github.com/projectdiscovery/dnsx/releases/download/v${version}/dnsx_${version}_macOS_${arch_alias}.zip",
            ["latest"] = { ref = "1.3.1" },
            ["1.3.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "ade8207185467df3768f08993a1b0140cdec5b5d2b735dc2213b90de5a2d3a1c",
                    aarch64 = "6b1681e4168cf6175facea723e16fca4ca2f99c3f9f83dea8c2b79ed20a3f417",
                },
            },
        },
        windows = {
            source = "https://github.com/projectdiscovery/dnsx/releases/download/v${version}/dnsx_${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "1.3.1" },
            ["1.3.1"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "112c2d62d67d26a1b940ed9d10d500d2aa1ee3e3e18393d181ac4969936b9d96",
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

local function required_files(exe)
    return { exe, "LICENSE.md", "README.md" }
end

function installed()
    return payload.present(required_files("dnsx"))
        or payload.present(required_files("dnsx.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then error("dnsx: install_file is empty") end
    local dir = pkginfo.install_dir()
    local normalized = archive:gsub("\\", "/")
    local parent = normalized:match("^(.*)/[^/]+$") or "."
    local is_win = os.getenv("OS") == "Windows_NT" or normalized:match("_windows_") ~= nil
    local exe = is_win and "dnsx.exe" or "dnsx"

    os.tryrm(dir)
    if os.isfile(archive) then
        if is_win then
            payload.unpack{}
        else
            fs.mkdir_p(dir)
            shell.exec({ "unzip", "-q", "-o", archive, "-d", dir })
        end
    else
        fs.mkdir_p(dir)
        for _, file in ipairs(required_files(exe)) do
            if os.isfile(parent .. "/" .. file) then
                os.mv(parent .. "/" .. file, dir .. "/" .. file)
            end
        end
    end
    payload.require(required_files(exe))
    if not is_win then shell.exec({ "chmod", "+x", dir .. "/" .. exe }) end
    return true
end

function config()
    xvm.add("dnsx", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("dnsx")
    return true
end
