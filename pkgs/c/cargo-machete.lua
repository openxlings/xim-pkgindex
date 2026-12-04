-- Official release archives; every SHA256 matches its upstream sidecar.
-- Linux uses static musl binaries. Windows receives the declared CRT app-local.
package = {
    spec = "2",
    name = "cargo-machete",
    description = "Find unused dependencies in Rust projects without compiling them",
    homepage = "https://github.com/bnjbvr/cargo-machete",
    repo = "https://github.com/bnjbvr/cargo-machete",
    authors = { "Benjamin Bouvier" },
    maintainers = { "FarnaHerry" },
    licenses = { "MIT" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "development", "tools" },
    keywords = { "rust", "cargo", "dependencies", "unused" },
    programs = { "cargo-machete" },
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/bnjbvr/cargo-machete/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/bnjbvr/cargo-machete/releases/download/${tag}/cargo-machete-v${version}-x86_64-unknown-linux-musl.tar.gz",
                        aarch64 = "https://github.com/bnjbvr/cargo-machete/releases/download/${tag}/cargo-machete-v${version}-aarch64-unknown-linux-musl.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/bnjbvr/cargo-machete/releases/download/${tag}/cargo-machete-v${version}-x86_64-apple-darwin.tar.gz",
                        aarch64 = "https://github.com/bnjbvr/cargo-machete/releases/download/${tag}/cargo-machete-v${version}-aarch64-apple-darwin.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/bnjbvr/cargo-machete/releases/download/${tag}/cargo-machete-v${version}-x86_64-pc-windows-msvc.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/bnjbvr/cargo-machete/releases/download/v${version}/cargo-machete-v${version}-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "0.10.1" },
            ["0.10.1"] = {
                sha256 = {
                    x86_64 = "785d381985140ffa172246d82089adeb7f2eb9c774d961c48f77a4494023afb5",
                    aarch64 = "32271da65eee1b52af60aad7ed34c0466d05b58988fbaeadda510bcef5765282",
                },
            },
        },
        macosx = {
            source = "https://github.com/bnjbvr/cargo-machete/releases/download/v${version}/cargo-machete-v${version}-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "0.10.1" },
            ["0.10.1"] = {
                sha256 = {
                    x86_64 = "19c7384d636a27032ff0b4695b67e79b75a366e5c0573b220bd12bc71b59b435",
                    aarch64 = "0659860970e26179d730d1a2e99fc6513e41fea122ad5451d7ae43234fc1ebab",
                },
            },
        },
        windows = {
            deps = { runtime = { "xim:vcruntime" } },
            source = "https://github.com/bnjbvr/cargo-machete/releases/download/v${version}/cargo-machete-v${version}-${arch}-pc-windows-msvc.tar.gz",
            ["latest"] = { ref = "0.10.1" },
            ["0.10.1"] = {
                sha256 = { x86_64 = "64bd4ceae7680af1d1468cc1edbe09c9bea6221f4f525231c8213666eb01fa5a" },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    local files = { "LICENSE.md", "README.md" }
    local dlls = {}
    if os.getenv("OS") == "Windows_NT" then
        files[#files + 1] = "cargo-machete.exe"
        local crt = pkginfo.dep_install_dir("xim:vcruntime")
        if not crt then return nil end
        dlls = fs.files(crt .. "/bin")
        if not dlls or #dlls == 0 then return nil end
        for _, dll in ipairs(dlls) do
            files[#files + 1] = dll:gsub("\\", "/"):match("([^/]+)$")
        end
    else
        files[#files + 1] = "cargo-machete"
    end
    return files, dlls
end

function installed()
    local files = required_files()
    return files ~= nil and payload.present(files)
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local root = assert(archive:match("([^/]+)%.tar%.gz$"), "cargo-machete: expected upstream tar.gz")
    payload.unpack({ extracted = root })
    local files, dlls = required_files()
    assert(files, "cargo-machete: xim:vcruntime payload is missing")
    for _, dll in ipairs(dlls) do
        os.cp(dll, pkginfo.install_dir())
    end
    payload.require(files)
    return true
end

function config()
    xvm.add("cargo-machete", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("cargo-machete")
    return true
end
