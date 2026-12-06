-- Official portable release archives, with upstream SHA256 sidecars checked.
-- Linux binaries are musl static/static-PIE (no interpreter or DT_NEEDED).
-- macOS currently has ARM64 only. Windows x64 needs Microsoft's CRT: copy
-- the declared provider's DLL set app-local without modifying PATH or the OS.
package = {
    spec = "2",
    name = "cargo-deny",
    description = "Cargo plugin for checking dependency licenses, advisories, bans and sources",
    homepage = "https://embarkstudios.github.io/cargo-deny/",
    repo = "https://github.com/EmbarkStudios/cargo-deny",
    docs = "https://embarkstudios.github.io/cargo-deny/",
    authors = { "Embark Studios", "Jake Shadle" },
    maintainers = { "FarnaHerry" },
    licenses = { "MIT", "Apache-2.0" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "development", "security", "tools" },
    keywords = { "cargo", "rust", "licenses", "advisories", "dependencies" },
    programs = { "cargo-deny" },
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/EmbarkStudios/cargo-deny/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/EmbarkStudios/cargo-deny/releases/download/${tag}/cargo-deny-${version}-x86_64-unknown-linux-musl.tar.gz",
                        aarch64 = "https://github.com/EmbarkStudios/cargo-deny/releases/download/${tag}/cargo-deny-${version}-aarch64-unknown-linux-musl.tar.gz",
                    },
                    macosx = {
                        aarch64 = "https://github.com/EmbarkStudios/cargo-deny/releases/download/${tag}/cargo-deny-${version}-aarch64-apple-darwin.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/EmbarkStudios/cargo-deny/releases/download/${tag}/cargo-deny-${version}-x86_64-pc-windows-msvc.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/EmbarkStudios/cargo-deny/releases/download/${version}/cargo-deny-${version}-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "0.22.2" },
            ["0.22.2"] = {
                sha256 = {
                    x86_64 = "9f831cfb5d03a5093c0810091a7bd3b5e4724a1288cbe5718d8ce8cef2590adf",
                    aarch64 = "e35a08517fd126a360361b316af76fbbbb55e608ce765010a9b5a537851b80fd",
                },
            },
        },
        macosx = {
            source = "https://github.com/EmbarkStudios/cargo-deny/releases/download/${version}/cargo-deny-${version}-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "0.22.2" },
            ["0.22.2"] = {
                sha256 = { aarch64 = "901e729e66a544985d85762b75d6e109e06a67372c8176a4faf7ef30ec2468cd" },
            },
        },
        windows = {
            deps = { runtime = { "xim:vcruntime" } },
            source = "https://github.com/EmbarkStudios/cargo-deny/releases/download/${version}/cargo-deny-${version}-${arch}-pc-windows-msvc.tar.gz",
            ["latest"] = { ref = "0.22.2" },
            ["0.22.2"] = {
                sha256 = { x86_64 = "da696b3647f5a661d599807cadb13ed120e56fb421ee3ef113082c274194572c" },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    local files = { "LICENSE-MIT", "LICENSE-APACHE", "README.md" }
    local dlls = {}
    if os.getenv("OS") == "Windows_NT" then
        files[#files + 1] = "cargo-deny.exe"
        local crt = pkginfo.dep_install_dir("xim:vcruntime")
        if not crt then return nil end
        dlls = fs.files(crt .. "/bin")
        if not dlls or #dlls == 0 then return nil end
        for _, dll in ipairs(dlls) do
            files[#files + 1] = dll:gsub("\\", "/"):match("([^/]+)$")
        end
    else
        files[#files + 1] = "cargo-deny"
    end
    return files, dlls
end

function installed()
    local files = required_files()
    return files ~= nil and payload.present(files)
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local root = assert(archive:match("([^/]+)%.tar%.gz$"), "cargo-deny: expected upstream tar.gz")
    payload.unpack({ extracted = root })
    local files, dlls = required_files()
    assert(files, "cargo-deny: xim:vcruntime payload is missing")
    for _, dll in ipairs(dlls) do
        os.cp(dll, pkginfo.install_dir())
    end
    payload.require(files)
    return true
end

function config()
    xvm.add("cargo-deny", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("cargo-deny")
    return true
end
