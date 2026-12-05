-- Official v4.0.5 assets and SHA256 values verified against GitHub release digests.
-- Upstream publishes client and daemon separately. The pinned updater supports
-- one resource per platform/architecture, not a second, version-coupled payload;
-- keep this package manual until it can update and verify both binaries together.
package = {
    spec = "2",
    name = "pueue",
    description = "A command-line task manager for sequential and parallel shell commands",
    homepage = "https://github.com/Nukesor/pueue",
    repo = "https://github.com/Nukesor/pueue",
    docs = "https://github.com/Nukesor/pueue/wiki",
    licenses = {"MIT", "Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "cli"},
    keywords = {"task", "queue", "shell", "daemon"},
    programs = {"pueue", "pueued"},
    xvm_enable = true,
    xpm = {
        linux = {
            source = "https://github.com/Nukesor/pueue/releases/download/v${version}/pueue-${arch}-unknown-linux-musl",
            ["latest"] = { ref = "4.0.5" },
            ["4.0.5"] = {
                sha256 = {
                    x86_64 = "5bf543b1861a5e5f449e38a5c6902cbcef473dca4d510023c22ec707b7c9307f",
                    aarch64 = "745a34f73719636dbb2b37b44e08c47f011dc46c13e49b84646abf3b88c7d3f5",
                },
            },
        },
        macosx = {
            source = "https://github.com/Nukesor/pueue/releases/download/v${version}/pueue-${arch}-apple-darwin",
            ["latest"] = { ref = "4.0.5" },
            ["4.0.5"] = {
                sha256 = {
                    aarch64 = "7b3bedb2ea9903250a741eb41fba29c6e5a066b34ae34d43eefaeb9713585c45",
                },
            },
        },
        windows = {
            -- Both PE binaries import VCRUNTIME140.dll; copy the declared CRT
            -- app-local rather than installing or configuring a system runtime.
            deps = { runtime = {"xim:vcruntime"} },
            source = "https://github.com/Nukesor/pueue/releases/download/v${version}/pueue-${arch}-pc-windows-msvc.exe",
            ["latest"] = { ref = "4.0.5" },
            ["4.0.5"] = {
                sha256 = {
                    x86_64 = "398cc179b732724bb901791b6ecc2938ac36be8fd408291299e832b7d43c80ee",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.winpath")

-- Match the already-resolved client filename, never infer the host architecture.
local DAEMONS = {
    ["4.0.5"] = {
        ["pueue-x86_64-unknown-linux-musl"] = {
            url = "https://github.com/Nukesor/pueue/releases/download/v4.0.5/pueued-x86_64-unknown-linux-musl",
            sha256 = "de73266add8b61d622bd011a078929a2a788609b7e8511fb07e9162e6977ad7e",
        },
        ["pueue-aarch64-unknown-linux-musl"] = {
            url = "https://github.com/Nukesor/pueue/releases/download/v4.0.5/pueued-aarch64-unknown-linux-musl",
            sha256 = "0b93fbd026d8df88010189e4e2f7d300a4f16354a6e4f9b2a81ec4bd072f6797",
        },
        ["pueue-aarch64-apple-darwin"] = {
            url = "https://github.com/Nukesor/pueue/releases/download/v4.0.5/pueued-aarch64-apple-darwin",
            sha256 = "18c377cdccb7714c5545d90cf18fcc592b17ae15d5900fe8dab2f8ca9288d6f1",
        },
        ["pueue-x86_64-pc-windows-msvc.exe"] = {
            url = "https://github.com/Nukesor/pueue/releases/download/v4.0.5/pueued-x86_64-pc-windows-msvc.exe",
            sha256 = "047a0dbe0148de8fcb6ec18c503a3709b466e80ac8449f14955290f5e8196937",
        },
    },
}

local function crt_payload()
    local dir = pkginfo.dep_install_dir("xim:vcruntime")
    return dir and fs.files(dir .. "/bin") or {}
end

function installed()
    local dir = pkginfo.install_dir()
    if os.isfile(dir .. "/pueue") and os.isfile(dir .. "/pueued") then return true end
    if not (os.isfile(dir .. "/pueue.exe") and os.isfile(dir .. "/pueued.exe")) then return false end
    local dlls = crt_payload()
    if #dlls == 0 then return false end
    for _, dll in ipairs(dlls) do
        if not os.isfile(dir .. "/" .. dll:match("[^/\\]+$")) then return false end
    end
    return true
end

function install()
    local src = pkginfo.install_file()
    local filename = src:match("[^/\\]+$")
    local resources = assert(DAEMONS[pkginfo.version()], "pueue: unverified daemon version")
    local daemon = assert(resources[filename], "pueue: no verified daemon for " .. filename)
    local windows = filename:match("%.exe$") ~= nil
    local suffix = windows and ".exe" or ""
    local dir = pkginfo.install_dir()
    local client_path = dir .. "/pueue" .. suffix
    local daemon_path = dir .. "/pueued" .. suffix
    if not os.isfile(src) then error("pueue: missing downloaded client at " .. src) end
    fs.mkdir_p(dir)

    local command_path = windows and winpath.native(daemon_path) or daemon_path
    system.exec(string.format('curl -fsSL -o "%s" "%s"', command_path, daemon.url))
    if not os.isfile(daemon_path) then error("pueue: missing daemon at " .. daemon_path) end
    local hash_command
    if windows then
        hash_command = 'certutil -hashfile "%s" SHA256'
    elseif filename:match("apple%-darwin$") then
        hash_command = 'shasum -a 256 "%s"'
    else
        hash_command = 'sha256sum "%s"'
    end
    local output = os.iorun(string.format(hash_command, command_path)) or ""
    local actual
    for line in output:gmatch("[^\r\n]+") do
        local hex = windows and line:gsub("%s+", "") or line:match("^%s*(%x+)")
        if hex and #hex == 64 then actual = hex:lower(); break end
    end
    if actual ~= daemon.sha256 then
        os.tryrm(daemon_path)
        error("pueue: daemon SHA256 mismatch: " .. tostring(actual))
    end
    os.mv(src, client_path)

    if windows then
        local dlls = crt_payload()
        if #dlls == 0 then error("pueue: missing CRT dependency payload") end
        for _, dll in ipairs(dlls) do
            os.cp(dll, dir)
            local target = dir .. "/" .. dll:match("[^/\\]+$")
            if not os.isfile(target) then error("pueue: missing app-local runtime at " .. target) end
        end
    else
        system.exec(string.format('chmod +x "%s" "%s"', client_path, daemon_path))
    end
    if not installed() then error("pueue: client/daemon payload is incomplete in " .. dir) end
    return true
end

function config()
    xvm.add("pueue", { bindir = pkginfo.install_dir() })
    xvm.add("pueued", { bindir = pkginfo.install_dir(), binding = "pueue@" .. pkginfo.version() })
    return true
end

function uninstall()
    xvm.remove("pueued")
    xvm.remove("pueue")
    return true
end
