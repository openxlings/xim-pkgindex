-- Official v4.0.5 client assets and SHA256 values verified against GitHub release digests.
-- The daemon ships as its own official release asset and package (xim:pueued);
-- depend on the compatible major series so client and daemon update cleanly.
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
    programs = {"pueue"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/Nukesor/pueue/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/Nukesor/pueue/releases/download/${tag}/pueue-x86_64-unknown-linux-musl",
                        aarch64 = "https://github.com/Nukesor/pueue/releases/download/${tag}/pueue-aarch64-unknown-linux-musl",
                    },
                    macosx = {
                        aarch64 = "https://github.com/Nukesor/pueue/releases/download/${tag}/pueue-aarch64-apple-darwin",
                    },
                    windows = {
                        x86_64 = "https://github.com/Nukesor/pueue/releases/download/${tag}/pueue-x86_64-pc-windows-msvc.exe",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            deps = { runtime = {"xim:pueued@4"} },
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
            deps = { runtime = {"xim:pueued@4"} },
            source = "https://github.com/Nukesor/pueue/releases/download/v${version}/pueue-${arch}-apple-darwin",
            ["latest"] = { ref = "4.0.5" },
            ["4.0.5"] = {
                sha256 = {
                    aarch64 = "7b3bedb2ea9903250a741eb41fba29c6e5a066b34ae34d43eefaeb9713585c45",
                },
            },
        },
        windows = {
            -- PE binary imports VCRUNTIME140.dll; deploy xim:vcruntime app-locally
            -- rather than installing or configuring a system runtime.
            deps = { runtime = {"xim:pueued@4", "xim:vcruntime"} },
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
import("xim.libxpkg.xvm")
import("xim.pkgindex.shell")

local function crt_payload()
    local dir = pkginfo.dep_install_dir("xim:vcruntime")
    return dir and fs.files(dir .. "/bin") or {}
end

function installed()
    local dir = pkginfo.install_dir()
    if os.isfile(dir .. "/pueue") then return true end
    if not os.isfile(dir .. "/pueue.exe") then return false end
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
    local binary_path = dir .. (windows and "/pueue.exe" or "/pueue")
    if not os.isfile(src) then error("pueue: missing downloaded binary at " .. src) end
    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(src, binary_path)
    if windows then
        local dlls = crt_payload()
        if #dlls == 0 then error("pueue: missing xim:vcruntime dependency payload") end
        for _, dll in ipairs(dlls) do
            os.cp(dll, dir)
            local target = dir .. "/" .. dll:match("[^/\\]+$")
            if not os.isfile(target) then error("pueue: missing app-local runtime at " .. target) end
        end
    else
        shell.exec({"chmod", "+x", binary_path})
    end
    if not installed() then error("pueue: payload is incomplete in " .. dir) end
    return true
end

function config()
    xvm.add("pueue", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("pueue")
    return true
end
