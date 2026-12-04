-- glider: fast, extensible proxy forwarding tool (nadoo/glider).
--
-- v0.16.4 is the upstream stable release (3710 GitHub stars, GPL-3.0).
-- Official archives and SHA-256 values were verified against the release
-- checksums.txt.  Each archive has one top-level directory named after the
-- archive and contains the glider executable plus documentation/configuration.
-- Only the executable is registered with xvm; systemd example files shipped in
-- the archive are inert and this recipe never installs or starts a service.

package = {
    spec = "2",
    name = "glider",
    description = "Fast, extensible proxy forwarding tool",
    homepage = "https://github.com/nadoo/glider",
    authors = {"nadoo"},
    maintainers = {"nadoo"},
    licenses = {"GPL-3.0"},
    repo = "https://github.com/nadoo/glider",
    docs = "https://github.com/nadoo/glider#readme",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "proxy", "tools"},
    keywords = {"glider", "proxy", "forwarder", "socks5", "http"},
    programs = {"glider"},
    xvm_enable = true,

    -- Only the upstream GLOBAL source is declared; no equivalent CN mirror
    -- asset has been verified for this release.
    extensions = {
        autoupdate = {
            source = "https://github.com/nadoo/glider/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/nadoo/glider/releases/download/${tag}/glider_${version}_linux_amd64.tar.gz",
                            aarch64 = "https://github.com/nadoo/glider/releases/download/${tag}/glider_${version}_linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/nadoo/glider/releases/download/${tag}/glider_${version}_darwin_amd64.tar.gz",
                            aarch64 = "https://github.com/nadoo/glider/releases/download/${tag}/glider_${version}_darwin_arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/nadoo/glider/releases/download/${tag}/glider_${version}_windows_amd64.zip",
                            aarch64 = "https://github.com/nadoo/glider/releases/download/${tag}/glider_${version}_windows_arm64.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/nadoo/glider/releases/download/v${version}/glider_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.16.4" },
            ["0.16.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "2b0f42d581b21545e27d5641caeb18896795620f25217f1b5d9fe2f02c685ea4",
                    aarch64 = "131af46690f56ef62c9b682f26fd4841ed4c1d2c53251b850ff1d513a8809e3b",
                },
            },
        },
        macosx = {
            source = "https://github.com/nadoo/glider/releases/download/v${version}/glider_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.16.4" },
            ["0.16.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "8bcf5bd976cf7a6e5f05bfdbbc98747cc40eb38174466c729c7f66e7166cb22d",
                    aarch64 = "419b478bf324ea57fd16b039dafd2e38e4198be8ffbbcfd61a1f69bec5ec7d75",
                },
            },
        },
        windows = {
            source = "https://github.com/nadoo/glider/releases/download/v${version}/glider_${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "0.16.4" },
            ["0.16.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e0c9687f06c8632902f6bd8e57e20fde28b8b047df602edeaa361c3e9f147cdd",
                    aarch64 = "052be5247efb3729dba5e646d9efffbd4cce1d3ebb956179e721f8c9e1d93ac2",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.pkgindex.shell")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function executable()
    return os.isfile(pkginfo.install_dir() .. "/glider")
        or os.isfile(pkginfo.install_dir() .. "/glider.exe")
end

function installed()
    return executable()
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    local normalized = archive:gsub("\\\\", "/")
    local filename = assert(normalized:match("([^/]+)$"), "glider: install_file is empty")
    local windows = filename:match("%.zip$") ~= nil
    local root = filename:gsub("%.tar%.gz$", ""):gsub("%.zip$", "")
    local exe = windows and "glider.exe" or "glider"

    payload.unpack({ extracted = root, strip = windows and 1 or nil })
    payload.require({ exe })
    if not windows then
        shell.exec({ "chmod", "+x", pkginfo.install_dir() .. "/" .. exe })
    end
    payload.require({ exe })
    return true
end

function config()
    xvm.add("glider", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("glider")
    return true
end
