-- Official v4.0.5 daemon assets and SHA256 values verified against GitHub release digests.
package = {
    spec = "2",
    name = "pueued",
    description = "Daemon for Pueue, executing and managing queued shell commands",
    homepage = "https://github.com/Nukesor/pueue",
    repo = "https://github.com/Nukesor/pueue",
    docs = "https://github.com/Nukesor/pueue/wiki",
    licenses = {"MIT", "Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "cli"},
    keywords = {"task", "queue", "shell", "daemon", "pueue"},
    programs = {"pueued"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/Nukesor/pueue/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/Nukesor/pueue/releases/download/${tag}/pueued-x86_64-unknown-linux-musl",
                        aarch64 = "https://github.com/Nukesor/pueue/releases/download/${tag}/pueued-aarch64-unknown-linux-musl",
                    },
                    macosx = {
                        aarch64 = "https://github.com/Nukesor/pueue/releases/download/${tag}/pueued-aarch64-apple-darwin",
                    },
                    windows = {
                        x86_64 = "https://github.com/Nukesor/pueue/releases/download/${tag}/pueued-x86_64-pc-windows-msvc.exe",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/Nukesor/pueue/releases/download/v${version}/pueued-${arch}-unknown-linux-musl",
            ["latest"] = { ref = "4.0.5" },
            ["4.0.5"] = {
                sha256 = {
                    x86_64 = "de73266add8b61d622bd011a078929a2a788609b7e8511fb07e9162e6977ad7e",
                    aarch64 = "0b93fbd026d8df88010189e4e2f7d300a4f16354a6e4f9b2a81ec4bd072f6797",
                },
            },
        },
        macosx = {
            source = "https://github.com/Nukesor/pueue/releases/download/v${version}/pueued-${arch}-apple-darwin",
            ["latest"] = { ref = "4.0.5" },
            ["4.0.5"] = {
                sha256 = {
                    aarch64 = "18c377cdccb7714c5545d90cf18fcc592b17ae15d5900fe8dab2f8ca9288d6f1",
                },
            },
        },
        windows = {
            -- PE binary imports VCRUNTIME140.dll; deploy xim:vcruntime app-locally
            -- rather than installing or configuring a system runtime.
            deps = { runtime = {"xim:vcruntime"} },
            source = "https://github.com/Nukesor/pueue/releases/download/v${version}/pueued-${arch}-pc-windows-msvc.exe",
            ["latest"] = { ref = "4.0.5" },
            ["4.0.5"] = {
                sha256 = {
                    x86_64 = "047a0dbe0148de8fcb6ec18c503a3709b466e80ac8449f14955290f5e8196937",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.shell")

local function crt_payload()
    local dir = pkginfo.dep_install_dir("xim:vcruntime")
    return dir and fs.files(dir .. "/bin") or {}
end

function installed()
    local dir = pkginfo.install_dir()
    if os.isfile(dir .. "/pueued") then return true end
    if not os.isfile(dir .. "/pueued.exe") then return false end
    local dlls = crt_payload()
    if #dlls == 0 then return false end
    for _, dll in ipairs(dlls) do
        if not os.isfile(dir .. "/" .. dll:match("[^/\\]+$")) then return false end
    end
    return true
end

function install()
    local src = tostring(pkginfo.install_file())
    local filename = src:match("[^/\\]+$") or ""
    local windows = filename:lower():match("%.exe$") ~= nil
    local dir = pkginfo.install_dir()
    local binary_path = dir .. (windows and "/pueued.exe" or "/pueued")
    if not os.isfile(src) then error("pueued: missing downloaded binary at " .. src) end
    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(src, binary_path)
    if windows then
        local dlls = crt_payload()
        if #dlls == 0 then error("pueued: missing xim:vcruntime dependency payload") end
        for _, dll in ipairs(dlls) do
            os.cp(dll, dir)
            local target = dir .. "/" .. dll:match("[^/\\]+$")
            if not os.isfile(target) then error("pueued: missing app-local runtime at " .. target) end
        end
    else
        shell.exec({"chmod", "+x", binary_path})
    end
    if not installed() then error("pueued: payload is incomplete in " .. dir) end
    return true
end

function config()
    xvm.add("pueued", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("pueued")
    return true
end
