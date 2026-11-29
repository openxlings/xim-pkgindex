-- genact - a nonsense activity generator (svenstaro/genact).
--
-- v1.6.0 upstream publishes flat, extensionless executables for Linux and
-- macOS plus a .exe for Windows.  The four resources below were downloaded
-- from the signed v1.6.0 release and checked with sha256sum.  Linux builds
-- are static musl ELF files; the macOS build is x86_64 Mach-O.  The Windows
-- PE imports VCRUNTIME140.dll, so the package copies the x86_64 CRT supplied
-- by xim:vcruntime beside genact.exe rather than changing the host system.
--
-- The upstream binaries do not carry a separate licence file.  The project
-- declares MIT in Cargo.toml and LICENSE at the tagged source tree; those
-- authoritative sources are retained in the metadata below.
package = {
    spec = "2",

    name = "genact",
    description = "A nonsense activity generator",
    homepage = "https://github.com/svenstaro/genact",
    authors = {"Sven-Hendrik Haase"},
    maintainers = {"https://github.com/svenstaro/genact/graphs/contributors"},
    licenses = {"MIT"},
    repo = "https://github.com/svenstaro/genact",
    docs = "https://github.com/svenstaro/genact#readme",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "tools", "fun"},
    keywords = {"genact", "activity", "generator", "terminal", "rust"},

    programs = {"genact"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/svenstaro/genact/releases",
            resources = {
                -- No CN mirror has been independently verified; keep only
                -- the required upstream leg until one has matching bytes.
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/svenstaro/genact/releases/download/${tag}/genact-${version}-x86_64-unknown-linux-musl",
                            aarch64 = "https://github.com/svenstaro/genact/releases/download/${tag}/genact-${version}-aarch64-unknown-linux-musl",
                        },
                        macosx = {
                            x86_64 = "https://github.com/svenstaro/genact/releases/download/${tag}/genact-${version}-x86_64-apple-darwin",
                        },
                        windows = {
                            x86_64 = "https://github.com/svenstaro/genact/releases/download/${tag}/genact-${version}-x86_64-pc-windows-msvc.exe",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/svenstaro/genact/releases/download/v${version}/genact-${version}-${arch}-unknown-linux-musl",
            ["latest"] = { ref = "1.6.0" },
            ["1.6.0"] = {
                sha256 = {
                    x86_64 = "ce6ad0615dc0b767194ffa86aeae78d04bfdda42909e465ce69b846e81903a48",
                    aarch64 = "aff55a2adcfff6cafe530d1629d4a7d58332682b2b7bc7f8f405e7d9e44d7e1a",
                },
            },
        },
        macosx = {
            source = "https://github.com/svenstaro/genact/releases/download/v${version}/genact-${version}-${arch}-apple-darwin",
            ["latest"] = { ref = "1.6.0" },
            ["1.6.0"] = {
                -- Upstream v1.6.0 has no native aarch64 macOS asset.
                sha256 = {
                    x86_64 = "4b02f8f2d7383d41a07aa96b9c48ee6556fa61f5f457c90ee5980ebcee8686c6",
                },
            },
        },
        windows = {
            deps = { runtime = {"xim:vcruntime"} },
            source = "https://github.com/svenstaro/genact/releases/download/v${version}/genact-${version}-${arch}-pc-windows-msvc.exe",
            ["latest"] = { ref = "1.6.0" },
            ["1.6.0"] = {
                sha256 = {
                    x86_64 = "3cb0c7059786e8110d837675f0ec9a2178609c56f3b1aa1d2b773f8cb9bcfb61",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")

local function is_windows()
    local dir = tostring(pkginfo.install_dir() or "")
    local source = tostring(pkginfo.install_file() or "")
    return os.getenv("OS") == "Windows_NT"
        or dir:match("^[A-Za-z]:") ~= nil
        or source:lower():match("windows%-msvc%.exe$") ~= nil
end

local function executable_path()
    local name = is_windows() and "genact.exe" or "genact"
    return pkginfo.install_dir() .. "/" .. name
end

local function runtime_installed()
    if type(pkginfo.dep_install_dir) ~= "function" then
        return false
    end
    local crt = pkginfo.dep_install_dir("xim:vcruntime")
    if not crt then
        return false
    end
    local runtime_files = fs.files(crt .. "/bin") or {}
    if #runtime_files == 0 then
        return false
    end
    for _, dll in ipairs(runtime_files) do
        local name = dll:gsub("\\\\", "/"):match("([^/]+)$")
        if not name or not os.isfile(pkginfo.install_dir() .. "/" .. name) then
            return false
        end
    end
    return true
end

function installed()
    if not os.isfile(executable_path()) then
        return false
    end
    return not is_windows() or runtime_installed()
end

function install()
    local source = tostring(pkginfo.install_file() or "")
    if source == "" or not os.isfile(source) then
        error("genact: downloaded executable is missing: " .. source)
    end

    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    local target = executable_path()
    os.mv(source, target)

    if is_windows() then
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                          "genact: xim:vcruntime payload directory is missing")
        local runtime_files = fs.files(crt .. "/bin") or {}
        if #runtime_files == 0 then
            error("genact: xim:vcruntime payload has no DLLs")
        end
        for _, dll in ipairs(runtime_files) do
            if not os.isfile(dll) then
                error("genact: missing CRT file " .. dll)
            end
            local name = dll:gsub("\\\\", "/"):match("([^/]+)$")
            os.cp(dll, dir .. "/" .. name)
        end
    else
        system.exec(string.format('chmod +x "%s"', target))
    end

    if not installed() then
        error("genact: installed executable or runtime is missing")
    end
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
