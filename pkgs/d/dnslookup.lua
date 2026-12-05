-- Official v1.12.0 archives; SHA-256 checked against GitHub release asset digests.
-- Linux binaries are static Go ELFs; Windows imports only kernel32.dll.
-- Upstream does not publish a Windows arm64 archive.
package = {
    spec = "2",
    name = "dnslookup",
    description = "DNS lookup utility supporting plain DNS, DoH, DoT, DoQ and DNSCrypt",
    homepage = "https://github.com/ameshkov/dnslookup",
    authors = {"Andrey Meshkov"},
    maintainers = {"ameshkov"},
    licenses = {"MIT"},
    repo = "https://github.com/ameshkov/dnslookup",
    docs = "https://github.com/ameshkov/dnslookup#readme",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "network"},
    keywords = {"dns", "doh", "dot", "doq", "dnscrypt"},
    programs = {"dnslookup"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/ameshkov/dnslookup/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/ameshkov/dnslookup/releases/download/${tag}/dnslookup-linux-amd64-${tag}.tar.gz",
                            aarch64 = "https://github.com/ameshkov/dnslookup/releases/download/${tag}/dnslookup-linux-arm64-${tag}.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/ameshkov/dnslookup/releases/download/${tag}/dnslookup-darwin-amd64-${tag}.tar.gz",
                            aarch64 = "https://github.com/ameshkov/dnslookup/releases/download/${tag}/dnslookup-darwin-arm64-${tag}.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/ameshkov/dnslookup/releases/download/${tag}/dnslookup-windows-amd64-${tag}.zip",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/ameshkov/dnslookup/releases/download/v${version}/dnslookup-linux-${arch_alias}-v${version}.tar.gz",
            ["latest"] = { ref = "1.12.0" },
            ["1.12.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "bedcf2a10777cd51d1b07a470e8573c4468497ef765d894bef445e0af61d2f07",
                    aarch64 = "bba37c4a370d7d21234f430559e4987bc45f0a178d4b8b7c6b1809f763250702",
                },
            },
        },
        macosx = {
            source = "https://github.com/ameshkov/dnslookup/releases/download/v${version}/dnslookup-darwin-${arch_alias}-v${version}.tar.gz",
            ["latest"] = { ref = "1.12.0" },
            ["1.12.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "88eacf1d253bb754e984a76cce836b8df461e7edd24395c97aaaa5c525b5f908",
                    aarch64 = "209dc70ab33800c1986945c890e7342fe06e5c9a284524e11e0d02cb3c51fcdd",
                },
            },
        },
        windows = {
            source = "https://github.com/ameshkov/dnslookup/releases/download/v${version}/dnslookup-windows-${arch_alias}-v${version}.zip",
            ["latest"] = { ref = "1.12.0" },
            ["1.12.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "eed786e7dd4e7b9b89913ed1c4eb8b62304d895fe8e0ffa6b9eb5f7aa4972593",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    local windows = tostring(pkginfo.install_file()):match("%.zip$") ~= nil
    return {windows and "dnslookup.exe" or "dnslookup", "LICENSE", "README.md"}
end

function install()
    payload.unpack{
        extracted = {"linux-amd64", "linux-arm64", "darwin-amd64", "darwin-arm64", "windows-amd64"},
        strip = 1,
    }
    payload.require(required_files())
    return true
end

function config()
    xvm.add("dnslookup", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("dnslookup")
    return true
end
