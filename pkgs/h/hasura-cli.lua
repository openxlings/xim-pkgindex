-- Official CLI assets, not the graphql-engine server. Linux files are UPX-packed
-- static ELF executables (not gzip archives); Darwin is Mach-O and Windows PE.
-- All five v2.51.9 downloads match their GitHub release-asset SHA256 digests.
package = {
    spec = "2",
    name = "hasura-cli",
    description = "Hasura CLI for GraphQL Engine projects, metadata and migrations",
    homepage = "https://hasura.io",
    repo = "https://github.com/hasura/graphql-engine",
    docs = "https://hasura.io/docs/2.0/hasura-cli/overview/",
    licenses = { "Apache-2.0" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "database" },
    keywords = { "hasura", "graphql", "metadata", "migrations" },
    programs = { "hasura" },
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/hasura/graphql-engine/releases",
            -- The monorepo also releases other products. Only numeric v-tags
            -- with the complete required CLI asset matrix can advance this CLI.
            tag = "v${version}",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/hasura/graphql-engine/releases/download/${tag}/cli-hasura-linux-amd64",
                            aarch64 = "https://github.com/hasura/graphql-engine/releases/download/${tag}/cli-hasura-linux-arm64",
                        },
                        macosx = {
                            x86_64 = "https://github.com/hasura/graphql-engine/releases/download/${tag}/cli-hasura-darwin-amd64",
                            aarch64 = "https://github.com/hasura/graphql-engine/releases/download/${tag}/cli-hasura-darwin-arm64",
                        },
                        windows = {
                            x86_64 = "https://github.com/hasura/graphql-engine/releases/download/${tag}/cli-hasura-windows-amd64.exe",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/hasura/graphql-engine/releases/download/v${version}/cli-hasura-linux-${arch_alias}",
            ["latest"] = { ref = "2.51.9" },
            ["2.51.9"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "c4627994ea9e8678ee8c38f2ec5d3c4ea4b027cb9df90dff08003cc00b4160fc",
                    aarch64 = "5eb9b7d9665a3664b4f22cc6f3cd4737f3d7a4941992d932df7fcc7266e7c0bc",
                },
            },
        },
        macosx = {
            source = "https://github.com/hasura/graphql-engine/releases/download/v${version}/cli-hasura-darwin-${arch_alias}",
            ["latest"] = { ref = "2.51.9" },
            ["2.51.9"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "3609c13b1c89fc077944c30eb612925973901e5033c01cb04b7d17ac3f9e35df",
                    aarch64 = "09dee456de970453df1843d9c1757ede2b627f45397927b496817412d0afd726",
                },
            },
        },
        windows = {
            source = "https://github.com/hasura/graphql-engine/releases/download/v${version}/cli-hasura-windows-${arch_alias}.exe",
            ["latest"] = { ref = "2.51.9" },
            ["2.51.9"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "98b037d95f582183af2bb732918c1f61412c5f3c79a7b2d96e1762c1bccb699b",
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
    return { os.getenv("OS") == "Windows_NT" and "hasura.exe" or "hasura" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local src = pkginfo.install_file()
    if not os.isfile(src) then error("hasura-cli: executable payload missing: " .. tostring(src)) end
    local dir = pkginfo.install_dir()
    local files = required_files()
    local target = dir .. "/" .. files[1]
    fs.mkdir_p(dir)
    os.cp(src, target)
    if files[1] == "hasura" then shell.exec({ "chmod", "+x", target }) end
    payload.require(files)
    return true
end

function config()
    -- Do not run the CLI during installation: first-run config/telemetry and
    -- update checks belong to an explicit user invocation, not package hooks.
    xvm.add("hasura", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("hasura")
    return true
end
