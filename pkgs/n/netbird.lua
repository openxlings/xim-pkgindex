-- NetBird command-line client for joining and managing private networks.
-- Release archives contain the standalone CLI (netbird[.exe]) and both
-- BSD-3-Clause and AGPL license texts; only the CLI and notices are installed.
-- This recipe never starts a service, logs in, or changes networking.
-- SHA256 values are the official GitHub release asset digests and were checked
-- against all six downloaded archives. The release's LICENSE identifies the
-- repository client as BSD-3-Clause (management/, signal/, relay/, combined/
-- use AGPL-3.0); these CLI archives include both license texts.
package = {
    spec = "2",
    name = "netbird",
    description = "CLI client for NetBird overlay networks",
    homepage = "https://netbird.io/",
    authors = {"NetBird GmbH & AUTHORS"},
    maintainers = {"https://github.com/netbirdio/netbird/graphs/contributors"},
    licenses = {"BSD-3-Clause"},
    repo = "https://github.com/netbirdio/netbird",
    docs = "https://docs.netbird.io/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "tools"},
    keywords = {"netbird", "vpn", "wireguard", "networking"},
    programs = {"netbird"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/netbirdio/netbird/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/netbirdio/netbird/releases/download/${tag}/netbird_${version}_linux_amd64.tar.gz",
                            aarch64 = "https://github.com/netbirdio/netbird/releases/download/${tag}/netbird_${version}_linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/netbirdio/netbird/releases/download/${tag}/netbird_${version}_darwin_amd64.tar.gz",
                            aarch64 = "https://github.com/netbirdio/netbird/releases/download/${tag}/netbird_${version}_darwin_arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/netbirdio/netbird/releases/download/${tag}/netbird_${version}_windows_amd64.tar.gz",
                            aarch64 = "https://github.com/netbirdio/netbird/releases/download/${tag}/netbird_${version}_windows_arm64.tar.gz",
                        },
                    },
                    required = true,
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/netbirdio/netbird/releases/download/v${version}/netbird_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.84.1" },
            ["0.84.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "2d570cd4edba9231bb2d71133d6d8128c19073d189ec319631ca43429b9e614e",
                    aarch64 = "8099c6095ff6dfe4468ae23095c65850d5c4ae3c823492e73574984d3553816e",
                },
            },
            ["0.84.1"] = {
                x86_64 = {
                    url = "https://github.com/netbirdio/netbird/releases/download/v0.84.1/netbird_0.84.1_linux_amd64.tar.gz",
                    sha256 = "f15fa32026307d58e41f8a7905d5f5448f902b3cb9af912f807fcc90aba18ded",
                },
                aarch64 = {
                    url = "https://github.com/netbirdio/netbird/releases/download/v0.84.1/netbird_0.84.1_linux_arm64.tar.gz",
                    sha256 = "e5d5fd19c1ae05d1028b25759abd607754ea0f55377971f80ab9ac1818998ad8",
                },
            },
        },
        macosx = {
            source = "https://github.com/netbirdio/netbird/releases/download/v${version}/netbird_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.84.1" },
            ["0.84.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "514e0b6f02c0d618ac73a87545a476d0436acf1ec3f426a42875124e6ff92064",
                    aarch64 = "35474a4cb7ff2295c6f6eee3494747c017f61f711b9db2c5c5d45fc649d63a05",
                },
            },
            ["0.84.1"] = {
                x86_64 = {
                    url = "https://github.com/netbirdio/netbird/releases/download/v0.84.1/netbird_0.84.1_darwin_amd64.tar.gz",
                    sha256 = "3f1bfd277ada033f5597d7e21e4f07775310846921f487a101a584d71f1fa373",
                },
                aarch64 = {
                    url = "https://github.com/netbirdio/netbird/releases/download/v0.84.1/netbird_0.84.1_darwin_arm64.tar.gz",
                    sha256 = "562fd181103e9d62340a7bb1b5cebde57d8823beb310a0b92205d4f2d2f83145",
                },
            },
        },
        windows = {
            source = "https://github.com/netbirdio/netbird/releases/download/v${version}/netbird_${version}_windows_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.84.1" },
            ["0.84.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "a6bae4176f4d2f70d05b2b52f2be88122d49b5e1190f5812c83a63ced5a9fe3f",
                    aarch64 = "906df8b2070690cb33649db10d2dbc0b8479865dacce1ec4fd2767848b4f6e14",
                },
            },
            ["0.84.1"] = {
                x86_64 = {
                    url = "https://github.com/netbirdio/netbird/releases/download/v0.84.1/netbird_0.84.1_windows_amd64.tar.gz",
                    sha256 = "fb727b988aec271beb2afa48622c7d5cc935ed6a0fc99feb2c35efe098f1271a",
                },
                aarch64 = {
                    url = "https://github.com/netbirdio/netbird/releases/download/v0.84.1/netbird_0.84.1_windows_arm64.tar.gz",
                    sha256 = "c1d2c5eb3ed6271d958e7366fc6b1800b251cdf438f186849c906efad9a60870",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function executable()
    if os.getenv("SystemRoot") or os.getenv("SYSTEMROOT") then
        return "netbird.exe"
    end
    return "netbird"
end

local function required_files()
    return { executable(), "LICENSE", "LICENSES/BSD-3-Clause.txt", "LICENSES/AGPL-3.0.txt" }
end

function installed()
    return payload.present(required_files())
end
function install()
    local archive = tostring(pkginfo.install_file())
    local normalized = archive:gsub("\\", "/")
    local parent = normalized:match("^(.*)/[^/]+$") or "."
    local filename = normalized:match("([^/]+)$") or ""
    local stem = filename:gsub("%.tar%.gz$", "")
    local exe = executable()
    local flat = parent .. "/" .. exe
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    -- xlings extracts flat tarballs beside the archive; retain the upstream
    -- license notices without executing any of its installation scripts.
    if os.isfile(flat) then
        os.mv(flat, dir .. "/" .. exe)
        os.mv(parent .. "/LICENSE", dir .. "/LICENSE")
        os.mv(parent .. "/LICENSES", dir .. "/LICENSES")
    else
        if stem == "" then
            error("netbird: cannot derive extracted directory from " .. archive)
        end
        payload.unpack{extracted = stem}
    end
    payload.require(required_files())
    return true
end

function config()
    xvm.add("netbird", {bindir = pkginfo.install_dir()})
    return true
end

function uninstall()
    xvm.remove("netbird")
    return true
end
