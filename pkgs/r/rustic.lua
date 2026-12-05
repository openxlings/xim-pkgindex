-- Official upstream musl binaries are static on both Linux architectures.
-- Windows needs the declared VC runtime copied beside rustic.exe.
-- Install only the executable and bundled PDF; never activate example configs,
-- create a backup repository, schedule backups, or invoke self-update.
package = {
    spec = "2",
    name = "rustic",
    description = "Fast, encrypted, deduplicated backups compatible with restic repositories",
    homepage = "https://rustic.cli.rs/",
    repo = "https://github.com/rustic-rs/rustic",
    docs = "https://rustic.cli.rs/docs/",
    licenses = {"Apache-2.0", "MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "backup"},
    keywords = {"rustic", "backup", "encryption", "deduplication", "restic"},
    programs = {"rustic"},
    xvm_enable = true,
    xpm = {
        linux = {
            source = "https://github.com/rustic-rs/rustic/releases/download/v${version}/rustic-v${version}-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "0.12.0" },
            ["0.12.0"] = { sha256 = {
                x86_64 = "c7dc0772bb6e81f9acdcd7c2642c076c99455b20e3a57b2dfc1b7caee0035184",
                aarch64 = "192d0701216edecba4d523b5ce0e1183b3904140791789ee4974bf70b41b483b",
            } },
        },
        macosx = {
            source = "https://github.com/rustic-rs/rustic/releases/download/v${version}/rustic-v${version}-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "0.12.0" },
            ["0.12.0"] = { sha256 = {
                x86_64 = "39e71b0c745a416de6258018e5a74cf5ee80749a6e14a55b686dd671d9ec529a",
                aarch64 = "a8f7ddf306bdad9dca7670fba9a009509300190f84fe7fb8efde5997ccd37348",
            } },
        },
        windows = {
            deps = { runtime = { "xim:vcruntime" } },
            source = "https://github.com/rustic-rs/rustic/releases/download/v${version}/rustic-v${version}-${arch}-pc-windows-msvc.tar.gz",
            ["latest"] = { ref = "0.12.0" },
            -- No Windows ARM64 release artifact exists upstream.
            ["0.12.0"] = { sha256 = {
                x86_64 = "792bb1ecf32b9a01144f0316b5c1cb1e3e23fc20a8d9c2362e067d266e6ddfc9",
            } },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files(exe)
    local files = { exe, "docs/rustic-user-docs.pdf" }
    if exe == "rustic.exe" then
        local crt = pkginfo.dep_install_dir("xim:vcruntime")
        if not crt then return nil end
        local dlls = fs.files(crt .. "/bin") or {}
        if #dlls == 0 then return nil end
        -- The runtime package owns its filenames; validate its entire set,
        -- rather than pinning a particular compiler runtime in this recipe.
        for _, dll in ipairs(dlls) do
            files[#files + 1] = dll:gsub("\\", "/"):match("([^/]+)$")
        end
    end
    return files
end

function installed()
    if payload.present(required_files("rustic")) then return true end
    local windows = required_files("rustic.exe")
    return windows ~= nil and payload.present(windows)
end

function install()
    -- All five tarballs extract flat beside the archive. Move only our files,
    -- not the shared download/extraction directory or upstream config examples.
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local parent = archive:match("^(.*)/[^/]+$") or "."
    local windows = archive:find("pc-windows-msvc", 1, true) ~= nil
    local exe = windows and "rustic.exe" or "rustic"
    local dir = pkginfo.install_dir()
    fs.mkdir_p(dir .. "/docs")
    os.mv(parent .. "/" .. exe, dir .. "/" .. exe)
    os.mv(parent .. "/docs/rustic-user-docs.pdf", dir .. "/docs/rustic-user-docs.pdf")
    if windows then
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                           "rustic: xim:vcruntime payload directory is missing")
        for _, dll in ipairs(fs.files(crt .. "/bin") or {}) do
            os.cp(dll, dir)
        end
    end
    payload.require(assert(required_files(exe), "rustic: dependency runtime files are missing"))
    return true
end

function config()
    xvm.add("rustic", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("rustic")
    return true
end
