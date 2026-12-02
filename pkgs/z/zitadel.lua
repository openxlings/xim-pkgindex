-- Official Zitadel release archives contain the identity-server CLI. The
-- install hook extracts the archive only; running `zitadel start` and setting
-- up its database remain explicit user operations.
package = {
    spec = "2",
    name = "zitadel",
    description = "Identity and access management server CLI",
    homepage = "https://zitadel.com/",
    authors = {"ZITADEL"},
    licenses = {"AGPL-3.0"},
    repo = "https://github.com/zitadel/zitadel",
    docs = "https://zitadel.com/docs",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"identity", "security", "tools"},
    keywords = {"zitadel", "identity", "access-management", "iam"},
    programs = {"zitadel"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/zitadel/zitadel/releases",
            resources = {
                GLOBAL = { required = true, url = {
                    linux = {
                        x86_64 = "https://github.com/zitadel/zitadel/releases/download/${tag}/zitadel-linux-amd64.tar.gz",
                        aarch64 = "https://github.com/zitadel/zitadel/releases/download/${tag}/zitadel-linux-arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/zitadel/zitadel/releases/download/${tag}/zitadel-darwin-amd64.tar.gz",
                        aarch64 = "https://github.com/zitadel/zitadel/releases/download/${tag}/zitadel-darwin-arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/zitadel/zitadel/releases/download/${tag}/zitadel-windows-amd64.tar.gz",
                        aarch64 = "https://github.com/zitadel/zitadel/releases/download/${tag}/zitadel-windows-arm64.tar.gz",
                    },
                } },
            },
        },
    },

    -- SHA-256 values match the official checksums.txt for v4.21.0. The
    -- archives are direct upstream assets; no mirror has been verified.
    xpm = {
        linux = {
            source = "https://github.com/zitadel/zitadel/releases/download/v${version}/zitadel-linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "4.21.0" },
            ["4.21.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "9c56df95a211d9224386dd93ea4bb90f595bfd12e4bb5f2995e9e223eb3ed73b",
                    aarch64 = "f4aa1a719d865b11b06f284afb9529ea29764df7405bf2c151b2fdcfc77fdc87",
                },
            },
        },
        macosx = {
            source = "https://github.com/zitadel/zitadel/releases/download/v${version}/zitadel-darwin-${arch_alias}.tar.gz",
            ["latest"] = { ref = "4.21.0" },
            ["4.21.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "b224010eb2917554a4ab98a233b1f1a14ed3026ddbf04f7a6c46f93097c70e20",
                    aarch64 = "a1d2fb43cd9342a308dd8ca631ca4f59275e4e6e19bbf2b664eda979cf15c307",
                },
            },
        },
        windows = {
            source = "https://github.com/zitadel/zitadel/releases/download/v${version}/zitadel-windows-${arch_alias}.tar.gz",
            ["latest"] = { ref = "4.21.0" },
            ["4.21.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "9cf66d75b0be3af3e4824690c291bf49763e011fdf65d6af6dcc818cf703aa59",
                    aarch64 = "1cd61d9f1c3c13e0224ee202f1246565222897c04e48ba4d20a575654e1be122",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

local function executable()
    local dir = pkginfo.install_dir()
    return os.isfile(dir .. "/zitadel") or os.isfile(dir .. "/zitadel.exe")
end

function installed()
    return executable()
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    local normalized = archive:gsub("\\", "/")
    local filename = assert(normalized:match("([^/]+)$"), "zitadel: install_file is empty")
    local root = filename:gsub("%.tar%.gz$", "")
    local is_windows = root:match("^zitadel%-windows%-") ~= nil
    local exe = is_windows and "zitadel.exe" or "zitadel"

    payload.unpack({ extracted = root })
    payload.require({ exe })
    if not is_windows then
        shell.exec({ "chmod", "+x", pkginfo.install_dir() .. "/" .. exe })
    end
    payload.require({ exe })
    return true
end

function config()
    xvm.add(package.name, { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove(package.name)
    return true
end
