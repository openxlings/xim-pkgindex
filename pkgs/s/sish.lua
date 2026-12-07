-- Official v4.1.2 archives verified against upstream checksums and asset digests.
-- Linux amd64/arm64 are static Go ELF binaries; Windows imports kernel32 only.
-- macOS links only system libraries/frameworks. No managed runtime is needed.
package = {
    spec = "2",
    name = "sish",
    description = "HTTP(S), WebSocket and TCP tunnels to localhost using SSH",
    type = "package",
    homepage = "https://docs.ssi.sh",
    repo = "https://github.com/antoniomika/sish",
    docs = "https://docs.ssi.sh",
    authors = {"Antonio Mika"},
    licenses = {"MIT"},
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "tools"},
    keywords = {"ssh", "tunnel", "http", "websocket", "tcp"},
    programs = {"sish"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/antoniomika/sish/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/antoniomika/sish/releases/download/${tag}/sish-${version}.linux-amd64.tar.gz",
                        aarch64 = "https://github.com/antoniomika/sish/releases/download/${tag}/sish-${version}.linux-arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/antoniomika/sish/releases/download/${tag}/sish-${version}.darwin-amd64.tar.gz",
                        aarch64 = "https://github.com/antoniomika/sish/releases/download/${tag}/sish-${version}.darwin-arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/antoniomika/sish/releases/download/${tag}/sish-${version}.windows-amd64.zip",
                        aarch64 = "https://github.com/antoniomika/sish/releases/download/${tag}/sish-${version}.windows-arm64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        source = "https://github.com/antoniomika/sish/releases/download/v${version}/sish-${version}.${os}-${arch_alias}.${ext}",
        linux = {
            ["latest"] = { ref = "4.1.2" },
            ["4.1.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "8e23e1544d310ebfc3111e7ab61c0ce7f39e5f809d97fe511ef3bdcdbfd1ccce",
                    aarch64 = "dc04ebf3950eb38d5cf06271626100781b0ed25e408537ac16317fced12990c7",
                },
            },
        },
        macosx = {
            source = "https://github.com/antoniomika/sish/releases/download/v${version}/sish-${version}.darwin-${arch_alias}.tar.gz",
            ["latest"] = { ref = "4.1.2" },
            ["4.1.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e231a4e1a1961ac422dba6f72be0339ed7e037936ce3b47d07ed12ded2482553",
                    aarch64 = "696936f72838c3304498ec1893f6ae7d96ce4dce906973ac798c5d411f2b23db",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "4.1.2" },
            ["4.1.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "688ec017f5f4abd1e9038dd45c9af249ce9e18808d551d2c9a5d5d8c0dfa2b01",
                    aarch64 = "4cb9e5b64ff011c20eba2fd577eb83d576089aa38a1a2a4aa59c80edf90ce1ee",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    local exe = pkginfo.platform() == "windows" and "sish.exe" or "sish"
    return { exe, "LICENSE", "README.md" }
end

function installed()
    if payload.present(required_files()) then return pkginfo.version() end
    return false
end

function install()
    local archive = pkginfo.install_file():gsub("\\", "/")
    local stem = archive:match("([^/]+)$"):gsub("%.tar%.gz$", ""):gsub("%.zip$", "")
    payload.unpack { extracted = stem, strip = 1 }
    payload.require(required_files())
    return true
end

function config()
    xvm.add("sish", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("sish")
    return true
end
