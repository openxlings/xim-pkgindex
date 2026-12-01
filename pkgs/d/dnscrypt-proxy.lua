-- Official upstream archives, verified against GitHub asset SHA256 digests.
-- Linux roots: linux-x86_64 / linux-arm64; Windows: win64 / winarm
-- (winarm is PE ARM64). macOS zips are flat. All samples and LICENSE stay
-- inside the versioned payload; no service or system DNS configuration runs.
-- Manually maintained: upstream asset names/layouts differ by platform; each
-- update requires archive, loader and native CLI smoke verification.
package = {
    spec = "2",
    name = "dnscrypt-proxy",
    description = "Encrypted DNS proxy supporting DNSCrypt, DNS-over-HTTPS and anonymized DNS",
    homepage = "https://github.com/DNSCrypt/dnscrypt-proxy",
    repo = "https://github.com/DNSCrypt/dnscrypt-proxy",
    docs = "https://github.com/DNSCrypt/dnscrypt-proxy/wiki",
    authors = { "DNSCrypt" },
    maintainers = { "FarnaHerry" },
    licenses = { "ISC" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "network", "tools" },
    keywords = { "dns", "dnscrypt", "doh", "privacy" },
    programs = { "dnscrypt-proxy" },
    xvm_enable = true,
    xpm = {
        linux = {
            ["latest"] = { ref = "2.1.21" },
            ["2.1.21"] = {
                x86_64 = {
                    url = "https://github.com/DNSCrypt/dnscrypt-proxy/releases/download/2.1.21/dnscrypt-proxy-linux_x86_64-2.1.21.tar.gz",
                    sha256 = "22561e748066de5a4a6fc383d7a6bb0826c895b50afe34077a5784eee5e238c0",
                },
                aarch64 = {
                    url = "https://github.com/DNSCrypt/dnscrypt-proxy/releases/download/2.1.21/dnscrypt-proxy-linux_arm64-2.1.21.tar.gz",
                    sha256 = "233f5a2ca420af0721ae103f25d6d6b5b7eb2349c043d4396f8579002661c976",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "2.1.21" },
            ["2.1.21"] = {
                x86_64 = {
                    url = "https://github.com/DNSCrypt/dnscrypt-proxy/releases/download/2.1.21/dnscrypt-proxy-macos_x86_64-2.1.21.zip",
                    sha256 = "6a7a9d9d32c2e9410d6d9289ea596f54cb536695de3099bf2bd5b2a6e8dca581",
                },
                aarch64 = {
                    url = "https://github.com/DNSCrypt/dnscrypt-proxy/releases/download/2.1.21/dnscrypt-proxy-macos_arm64-2.1.21.zip",
                    sha256 = "7a629803a0eb992003edcfa37f164ddd91c9503115d8555d6a2025eecc8dadf0",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "2.1.21" },
            ["2.1.21"] = {
                x86_64 = {
                    url = "https://github.com/DNSCrypt/dnscrypt-proxy/releases/download/2.1.21/dnscrypt-proxy-win64-2.1.21.zip",
                    sha256 = "d4eaf32b53ed47351d7d4a92675fecd578f1a47f4fcdda0b31464ee6132ee033",
                },
                aarch64 = {
                    url = "https://github.com/DNSCrypt/dnscrypt-proxy/releases/download/2.1.21/dnscrypt-proxy-winarm-2.1.21.zip",
                    sha256 = "bd646eed71a57e8334a4339d792fe4c52e1a947e1934071318976d35ed350820",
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

local function required_files()
    local exe = os.getenv("OS") == "Windows_NT" and "dnscrypt-proxy.exe" or "dnscrypt-proxy"
    return {
        exe, "LICENSE", "example-dnscrypt-proxy.toml", "localhost.pem",
        "example-allowed-ips.txt", "example-allowed-names.txt",
        "example-blocked-ips.txt", "example-blocked-names.txt",
        "example-captive-portals.txt", "example-cloaking-rules.txt",
        "example-forwarding-rules.txt",
    }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file())
    if archive:match("dnscrypt%-proxy%-macos_") then
        -- macOS archives have no top-level directory to move.
        os.tryrm(pkginfo.install_dir())
        fs.mkdir_p(pkginfo.install_dir())
        system.exec(string.format('/usr/bin/ditto -x -k "%s" "%s"', archive, pkginfo.install_dir()))
    else
        payload.unpack{
            extracted = { "linux-x86_64", "linux-arm64", "win64", "winarm" },
            strip = 1,
        }
    end
    payload.require(required_files())
    return true
end

function config()
    xvm.add("dnscrypt-proxy", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("dnscrypt-proxy")
    return true
end
