-- Upstream archives are flat: hl on Unix, hl.exe on Windows.
-- Linux uses the static musl builds; Windows imports only OS DLLs.
package = {
    spec = "2",
    name = "hl",
    description = "High-performance JSON and logfmt log viewer",
    homepage = "https://github.com/pamburus/hl",
    repo = "https://github.com/pamburus/hl",
    docs = "https://github.com/pamburus/hl#readme",
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "tools"},
    keywords = {"hl", "logs", "json", "logfmt", "viewer"},
    programs = {"hl"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/pamburus/hl/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/pamburus/hl/releases/download/${tag}/hl-linux-x86_64-musl.tar.gz",
                        aarch64 = "https://github.com/pamburus/hl/releases/download/${tag}/hl-linux-arm64-musl.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/pamburus/hl/releases/download/${tag}/hl-macos-x86_64.tar.gz",
                        aarch64 = "https://github.com/pamburus/hl/releases/download/${tag}/hl-macos-arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/pamburus/hl/releases/download/${tag}/hl-windows.zip",
                        aarch64 = "https://github.com/pamburus/hl/releases/download/${tag}/hl-windows-arm64.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/pamburus/hl/releases/download/v${version}/hl-linux-${arch_alias}-musl.tar.gz",
            ["latest"] = { ref = "0.36.5" },
            ["0.36.5"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e38e8cd156bf7db377da6ce680166d0e330a0b77ded5f41ef69696ad0e8147bc",
                    aarch64 = "00efdc6e1b8de38174089555f1dc3846c93db9fb9252143a10b1a91f39dba7e8",
                },
            },
        },
        macosx = {
            source = "https://github.com/pamburus/hl/releases/download/v${version}/hl-macos-${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.36.5" },
            ["0.36.5"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "716b1092e93016c5bf7fa18a22d4faed62ca2d87c743d7f8e9de4d5d6349a950",
                    aarch64 = "cd3ecd9d7914175c12e2d8137ea1b299a0d71ba514eb60a2a673917075ed3eb7",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "0.36.5" },
            ["0.36.5"] = {
                x86_64 = {
                    url = "https://github.com/pamburus/hl/releases/download/v0.36.5/hl-windows.zip",
                    sha256 = "2e9ce4977e4d5f5ce26bd9184e9ae5550950b182a0a0f632c20b28bf1b48da2f",
                },
                aarch64 = {
                    url = "https://github.com/pamburus/hl/releases/download/v0.36.5/hl-windows-arm64.zip",
                    sha256 = "41271934c920f4ebb3f6f462f4d36882382d2abd421c5c94662fa5d4a6465554",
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

function installed()
    return payload.present({"hl"}) or payload.present({"hl.exe"})
end

function install()
    local archive = tostring(pkginfo.install_file())
    local is_windows = archive:match("%.zip$") ~= nil
    if is_windows then
        payload.unpack{}
    else
        -- Flat tarballs have no wrapper directory for payload.unpack to move.
        local dir = pkginfo.install_dir()
        os.tryrm(dir)
        fs.mkdir_p(dir)
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
    end
    payload.require({is_windows and "hl.exe" or "hl"})
    return true
end

function config()
    xvm.add("hl", {bindir = pkginfo.install_dir()})
    return true
end

function uninstall()
    xvm.remove("hl")
    return true
end
