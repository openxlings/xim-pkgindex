-- Official CLI archives contain one velero-v<version>-<os>-<arch> directory.
-- No server, Kubernetes resources, cloud credentials, or shell configuration are installed.
-- v1.19.0 hashes are from the upstream CHECKSUM release asset; Windows ARM64
-- is not published upstream and is intentionally absent from that resource map.

package = {
    spec = "2",
    name = "velero",
    description = "CLI for backing up, restoring and migrating Kubernetes applications",
    homepage = "https://velero.io",
    repo = "https://github.com/velero-io/velero",
    docs = "https://velero.io/docs/",
    maintainers = {"velero-io"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "tools", "kubernetes"},
    keywords = {"velero", "kubernetes", "backup", "restore", "migration"},
    programs = {"velero"},
    xvm_enable = true,

    -- Only official upstream assets; no CN mirror has been verified.
    extensions = {
        autoupdate = {
            source = "https://github.com/velero-io/velero/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/velero-io/velero/releases/download/${tag}/velero-${tag}-linux-amd64.tar.gz",
                            aarch64 = "https://github.com/velero-io/velero/releases/download/${tag}/velero-${tag}-linux-arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/velero-io/velero/releases/download/${tag}/velero-${tag}-darwin-amd64.tar.gz",
                            aarch64 = "https://github.com/velero-io/velero/releases/download/${tag}/velero-${tag}-darwin-arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/velero-io/velero/releases/download/${tag}/velero-${tag}-windows-amd64.tar.gz",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/velero-io/velero/releases/download/v${version}/velero-v${version}-linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.19.0" },
            ["1.19.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "048d6965f152e9fe3e39e290caa3e8297009eaaa071946ff414417de20281ffe",
                    aarch64 = "bd713bd4f616f47f18f1dad9ee85728e1158a95b213ca21356319401a4a8893e",
                },
            },
        },
        macosx = {
            source = "https://github.com/velero-io/velero/releases/download/v${version}/velero-v${version}-darwin-${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.19.0" },
            ["1.19.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "83071b950b1814f35fd502ecdff0805bdbb1e0246849684c2e2bea911869987d",
                    aarch64 = "fb76e79df2baa07b8094454383e0ffd96215ca9faa93cd3486e4ee8d83c0f052",
                },
            },
        },
        windows = {
            source = "https://github.com/velero-io/velero/releases/download/v${version}/velero-v${version}-windows-${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.19.0" },
            ["1.19.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "998a41ea4bd3b731e919e21d20752c3d3549e1cd345e2164a5338aeac598485e",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

function installed()
    return payload.present({ "velero", "LICENSE" })
        or payload.present({ "velero.exe", "LICENSE" })
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local extracted = archive:match("([^/]+)%.tar%.gz$")
    if not extracted then error("velero: expected an official .tar.gz archive") end
    local exe = extracted:find("-windows-", 1, true) and "velero.exe" or "velero"
    payload.unpack({ extracted = extracted })
    payload.require({ exe, "LICENSE" })
    return true
end

function config()
    xvm.add("velero", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("velero")
    return true
end
