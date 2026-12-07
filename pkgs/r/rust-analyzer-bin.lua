-- Official raw gzip executables on POSIX and flat Windows ZIPs, not VSIXs.
-- Linux musl x86_64 is dynamically linked to musl + libgcc_s; use GNU on
-- both architectures so the managed glibc/gcc-runtime closure is complete.
-- Manually maintained: the pinned updater's default tag grammar rejects
-- YYYY-MM-DD; its version:dash conversion would change upstream version keys.
package = {
    spec = "2",
    name = "rust-analyzer-bin",
    description = "Standalone Rust language server with offline syntax analysis",
    homepage = "https://rust-analyzer.github.io/",
    repo = "https://github.com/rust-lang/rust-analyzer",
    docs = "https://rust-analyzer.github.io/book/",
    licenses = { "Apache-2.0", "MIT" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "development", "tools" },
    keywords = { "rust", "lsp", "language-server", "ide" },
    programs = { "rust-analyzer" },
    xvm_enable = true,
    ci = { mirror = true },
    xpm = {
        linux = {
            source = "https://github.com/rust-lang/rust-analyzer/releases/download/${version}/rust-analyzer-${arch}-unknown-linux-gnu.gz",
            deps = { runtime = { "xim:glibc@>=2.39", "xim:gcc-runtime@15.1.0" } },
            ["latest"] = { ref = "2026-11-30" },
            ["2026-11-30"] = {
                sha256 = {
                    x86_64 = "15adb90cfe2abc96b96806de31f644e3230cc47e632c3da9af1912d0f53f1ba7",
                    aarch64 = "963b8bbe50952e433ac93d9158050605b6453953aa8ad729d1b6d2930f644fc7",
                },
            },
        },
        macosx = {
            source = "https://github.com/rust-lang/rust-analyzer/releases/download/${version}/rust-analyzer-${arch}-apple-darwin.gz",
            ["latest"] = { ref = "2026-11-30" },
            ["2026-11-30"] = {
                sha256 = {
                    x86_64 = "99e52ed45f12012fd008b3060c03613aecf27088fcf7f7cad40fcd6a6b675e41",
                    aarch64 = "117f70bf115bb3a280606e1b38d72ebf3782c8ba47d1ed1c71c58d302c2f047a",
                },
            },
        },
        windows = {
            source = "https://github.com/rust-lang/rust-analyzer/releases/download/${version}/rust-analyzer-${arch}-pc-windows-msvc.zip",
            ["latest"] = { ref = "2026-11-30" },
            ["2026-11-30"] = {
                sha256 = {
                    x86_64 = "54c1103bd2e9fa94a9814aebd053f0dd9a80a3b260830e5333ce448cbfc18a61",
                    aarch64 = "07abc1db32bb3886c4c46a25f2cdb7a126ea13c7cb6c13b37bc8ea53f698c67b",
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
    return { pkginfo.platform() == "windows" and "rust-analyzer.exe" or "rust-analyzer" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local dir = pkginfo.install_dir()
    local files = required_files()
    if archive:match("%.zip$") then
        payload.unpack { extracted = archive:match("([^/]+)%.zip$") }
    else
        local target = dir .. "/" .. files[1]
        local unpacked = archive:gsub("%.gz$", "")
        os.tryrm(dir)
        fs.mkdir_p(dir)
        if unpacked ~= archive and os.isfile(unpacked) then
            os.mv(unpacked, target)
        elseif archive:match("%.gz$") and os.isfile(archive) then
            shell.exec({ "sh", "-c", 'gzip -dc "$1" > "$2"', "_", archive, target })
        else
            error("rust-analyzer: gzip payload missing: " .. archive)
        end
        shell.exec({ "chmod", "+x", target })
    end
    return payload.require(files)
end

function config()
    xvm.add("rust-analyzer-bin", { type = "group" })
    -- rust.lua also owns this command. Flavor the shared program, while the
    -- distinct group keeps the real release key for package removal.
    xvm.add("rust-analyzer", {
        version = pkginfo.version() .. "-standalone",
        bindir = pkginfo.install_dir(),
        binding = "rust-analyzer-bin@" .. pkginfo.version(),
    })
    return true
end

local function stored_version(version)
    local dir = pkginfo.install_dir():gsub("\\", "/")
    local namespace = dir:match("/([^/]+)%-x%-rust%-analyzer%-bin/[^/]+$")
    if namespace and namespace ~= "xim" then return namespace .. ":" .. version end
    return version
end

function uninstall()
    xvm.remove("rust-analyzer", stored_version(pkginfo.version() .. "-standalone"))
    xvm.remove("rust-analyzer-bin", stored_version(pkginfo.version()))
    return true
end
