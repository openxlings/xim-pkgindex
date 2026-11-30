-- dnsproxy - DNS proxy supporting encrypted DNS protocols.
-- Official release v0.86.0 assets; see .agents/docs/dnsproxy.md for verification.
package = {
    spec = "2",
    name = "dnsproxy",
    description = "DNS proxy supporting DNS-over-HTTPS, DNS-over-TLS, DNS-over-QUIC, and DNSCrypt",
    type = "package",
    licenses = {"Apache-2.0"},
    repo = "https://github.com/AdguardTeam/dnsproxy",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    programs = {"dnsproxy"},
    xvm_enable = true,
    ci = { mirror = true },
    xpm = {
        linux = {
            ["latest"] = { ref = "0.86.0" },
            ["0.86.0"] = {
                x86_64 = { url = "https://github.com/AdguardTeam/dnsproxy/releases/download/v0.86.0/dnsproxy-linux-amd64-v0.86.0.tar.gz", sha256 = "17ac43f76ebfcedf547c663f6f31aa70e68b8eb6fc41d2fc37d3bfe21a2ced66" },
                aarch64 = { url = "https://github.com/AdguardTeam/dnsproxy/releases/download/v0.86.0/dnsproxy-linux-arm64-v0.86.0.tar.gz", sha256 = "eda840d39da0c2777ea2431d3d73407e813e3fc0e411bfe256a9fb4b97d08247" },
            },
        },
        macosx = {
            ["latest"] = { ref = "0.86.0" },
            ["0.86.0"] = {
                x86_64 = { url = "https://github.com/AdguardTeam/dnsproxy/releases/download/v0.86.0/dnsproxy-darwin-amd64-v0.86.0.tar.gz", sha256 = "14bbc3f9f561d0a2483ce402bc4510767086f0d60bf32d0a4213d53d1538457d" },
                aarch64 = { url = "https://github.com/AdguardTeam/dnsproxy/releases/download/v0.86.0/dnsproxy-darwin-arm64-v0.86.0.tar.gz", sha256 = "5964db3a45d39df4e41f74907f50657a80907c514355f9ad75b9666e3431d277" },
            },
        },
        windows = {
            ["latest"] = { ref = "0.86.0" },
            ["0.86.0"] = {
                x86_64 = { url = "https://github.com/AdguardTeam/dnsproxy/releases/download/v0.86.0/dnsproxy-windows-amd64-v0.86.0.zip", sha256 = "dedc186ddd4b96bf92474f91d972f67da0824e0141d09e3102fd96db9f8a0dbc" },
                aarch64 = { url = "https://github.com/AdguardTeam/dnsproxy/releases/download/v0.86.0/dnsproxy-windows-arm64-v0.86.0.zip", sha256 = "5e65305b3a45919fb766f547cc1ec728df818702a01c8afd6f1e9192afc84cb6" },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function expected_files(exe)
    return { exe, "LICENSE", "config.dist.yaml", "README.md" }
end

function installed()
    return payload.present(expected_files("dnsproxy"))
        or payload.present(expected_files("dnsproxy.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\\\", "/")
    local root = archive:match("dnsproxy%-([%w]+%-[%w]+)%-v[^/]+$")
    if not root then error("dnsproxy: cannot determine platform archive directory") end
    payload.unpack{ extracted = root, strip = 1 }
    local exe = root:match("^windows%-") and "dnsproxy.exe" or "dnsproxy"
    payload.require(expected_files(exe))
    return true
end

function config()
    xvm.add("dnsproxy", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("dnsproxy")
    return true
end
