-- Official flat zip payloads, checked against v1.2.1 checksums and asset digests.
-- Linux binaries are static. Upstream does not publish Windows ARM64.
-- Installation never reads credentials, queries providers, or starts services.
package = {
    spec = "2",
    name = "uncover",
    description = "Discover exposed assets using multiple internet search engines",
    homepage = "https://github.com/projectdiscovery/uncover",
    authors = {"ProjectDiscovery"},
    maintainers = {"projectdiscovery"},
    licenses = {"MIT"},
    repo = "https://github.com/projectdiscovery/uncover",
    docs = "https://docs.projectdiscovery.io/tools/uncover/overview",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "security", "cli", "tools"},
    keywords = {"uncover", "asset-discovery", "search", "go"},
    programs = {"uncover"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/projectdiscovery/uncover/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/projectdiscovery/uncover/releases/download/${tag}/uncover_${version}_linux_amd64.zip",
                            aarch64 = "https://github.com/projectdiscovery/uncover/releases/download/${tag}/uncover_${version}_linux_arm64.zip",
                        },
                        macosx = {
                            x86_64 = "https://github.com/projectdiscovery/uncover/releases/download/${tag}/uncover_${version}_macOS_amd64.zip",
                            aarch64 = "https://github.com/projectdiscovery/uncover/releases/download/${tag}/uncover_${version}_macOS_arm64.zip",
                        },
                        windows = {
                            x86_64 = "https://github.com/projectdiscovery/uncover/releases/download/${tag}/uncover_${version}_windows_amd64.zip",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/projectdiscovery/uncover/releases/download/v${version}/uncover_${version}_linux_${arch_alias}.zip",
            ["latest"] = { ref = "1.2.1" },
            ["1.2.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "72cfa1ceaf72ce499a0ed520b738178a99d369321dbc8e10f01e1dd6e1119322",
                    aarch64 = "c7b1341708ae877189cf58ca3039b0973e520285e3cd2c314961500163e076bf",
                },
            },
        },
        macosx = {
            source = "https://github.com/projectdiscovery/uncover/releases/download/v${version}/uncover_${version}_macOS_${arch_alias}.zip",
            ["latest"] = { ref = "1.2.1" },
            ["1.2.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "247d6e30bfdf002357fa42c807c3e63cc089b141e0b7a8710f97da7fe35971af",
                    aarch64 = "c569a9162bd40d707defc6153ed724f9f4ec8e18c1d2c097e3e3a413f385fa1e",
                },
            },
        },
        windows = {
            source = "https://github.com/projectdiscovery/uncover/releases/download/v${version}/uncover_${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "1.2.1" },
            ["1.2.1"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "09e10b9e0c8b0ec723b86d56af8f3b416bb462d6c85c831e53eeaf678d8f61fd",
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
    return payload.present(required_files("uncover"))
        or payload.present(required_files("uncover.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then error("uncover: install_file is empty") end
    local dir = pkginfo.install_dir()
    local normalized = archive:gsub("\\", "/")
    local parent = normalized:match("^(.*)/[^/]+$") or "."
    local is_win = os.getenv("OS") == "Windows_NT" or normalized:match("_windows_") ~= nil
    local exe = is_win and "uncover.exe" or "uncover"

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
    xvm.add("uncover", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("uncover")
    return true
end
