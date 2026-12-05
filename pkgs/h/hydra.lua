-- Ory Hydra v26.2.0: official CGO-disabled, non-SQLite binaries.
-- Linux/macOS deliberately use static-nosqlite (json1, no sqlite/hsm tags);
-- Windows uses the default CGO_ENABLED=0 build. SQLite/HSM are not included.
-- Both Linux ELFs have no PT_INTERP or dynamic section, so no glibc dependency.
-- All six flat archives were checked against upstream checksums.txt and bytes.
package = {
    spec = "2",
    name = "hydra",
    description = "Ory OAuth 2.0 and OpenID Connect server and administration CLI (without SQLite)",
    homepage = "https://www.ory.sh/hydra/",
    repo = "https://github.com/ory/hydra",
    docs = "https://www.ory.sh/docs/hydra/",
    authors = {"Ory"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "security", "network"},
    keywords = {"hydra", "ory", "oauth2", "oidc", "openid-connect"},
    programs = {"hydra"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/ory/hydra/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/ory/hydra/releases/download/${tag}/hydra_${version}-linux_static-nosqlite_64bit.tar.gz",
                        aarch64 = "https://github.com/ory/hydra/releases/download/${tag}/hydra_${version}-linux_static-nosqlite_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/ory/hydra/releases/download/${tag}/hydra_${version}-macOS_static-nosqlite_64bit.tar.gz",
                        aarch64 = "https://github.com/ory/hydra/releases/download/${tag}/hydra_${version}-macOS_static-nosqlite_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/ory/hydra/releases/download/${tag}/hydra_${version}-windows_64bit.zip",
                        aarch64 = "https://github.com/ory/hydra/releases/download/${tag}/hydra_${version}-windows_arm64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/ory/hydra/releases/download/v${version}/hydra_${version}-linux_static-nosqlite_${arch_alias}.tar.gz",
            ["latest"] = { ref = "26.2.0" },
            ["26.2.0"] = {
                arch_alias = { x86_64 = "64bit", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "7b0bb4f5f25ea08b22694bc4a1d1319c7c94fea9c1b96ae2a1f2f0dbbf6bdfa9",
                    aarch64 = "d7cb29a74b02b11912c5cd8b89c123173457769387873fa3d39039c9d8ab84e9",
                },
            },
        },
        macosx = {
            source = "https://github.com/ory/hydra/releases/download/v${version}/hydra_${version}-macOS_static-nosqlite_${arch_alias}.tar.gz",
            ["latest"] = { ref = "26.2.0" },
            ["26.2.0"] = {
                arch_alias = { x86_64 = "64bit", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "15b491466154f1793c4c3f1b20b16cc5396ab8da4cbbde0bc33c954e12b70ffb",
                    aarch64 = "f9e5bc605e43f750c298132b2c7650ffff18b6beb59a69e2d845509ce7afb7df",
                },
            },
        },
        windows = {
            source = "https://github.com/ory/hydra/releases/download/v${version}/hydra_${version}-windows_${arch_alias}.zip",
            ["latest"] = { ref = "26.2.0" },
            ["26.2.0"] = {
                arch_alias = { x86_64 = "64bit", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "2ba6bd7f8353181cb6d5a2f91e434b7b56ac78556c715d41b25899ee6c5b0e96",
                    aarch64 = "207e1c111f4ce9ff8217fa51d83bed3f33e08c31169d363e797d908370b5ec88",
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

local function required_files()
    local windows = os.getenv("OS") == "Windows_NT"
        or tostring(pkginfo.install_file() or ""):match("%.zip$") ~= nil
    return { windows and "hydra.exe" or "hydra", "LICENSE", "README.md", "CHANGELOG.md" }
end

function installed()
    assert(type(payload.present) == "function", "hydra requires the index payload module")
    return payload.present(required_files())
end

function install()
    assert(type(payload.require) == "function", "hydra requires the index payload module")
    local archive = tostring(pkginfo.install_file() or "")
    assert(archive ~= "" and os.isfile(archive), "hydra: release archive is missing")
    local dir = pkginfo.install_dir()
    if archive:match("%.zip$") then
        payload.unpack{}
    else
        -- Flat archives: extract this archive, never move the shared cache.
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({ "tar", "-xzf", archive, "-C", dir })
        shell.exec({ "chmod", "+x", dir .. "/hydra" })
    end
    payload.require(required_files())
    return true
end

function config()
    -- Register only: no daemon, database, ports, credentials or user config.
    xvm.add("hydra", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("hydra")
    return true
end
