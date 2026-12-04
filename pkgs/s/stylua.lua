-- StyLua v2.6.0 official release ZIPs, with checksums verified against GitHub's
-- release asset digests and locally downloaded bytes.
-- Linux uses the upstream musl archives; macOS has x86_64/aarch64 binaries.
-- Upstream does not publish a Windows aarch64 binary for this release.
package = {
    spec = "2",
    name = "stylua",
    description = "Opinionated Lua code formatter",
    homepage = "https://github.com/JohnnyMorganz/StyLua",
    repo = "https://github.com/JohnnyMorganz/StyLua",
    docs = "https://github.com/JohnnyMorganz/StyLua#readme",
    maintainers = {"JohnnyMorganz"},
    licenses = {"MPL-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"development", "tools"},
    keywords = {"lua", "formatter", "stylua"},
    programs = {"stylua"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/JohnnyMorganz/StyLua/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/JohnnyMorganz/StyLua/releases/download/v${version}/stylua-linux-x86_64-musl.zip",
                        aarch64 = "https://github.com/JohnnyMorganz/StyLua/releases/download/v${version}/stylua-linux-aarch64-musl.zip",
                    },
                    macosx = {
                        x86_64 = "https://github.com/JohnnyMorganz/StyLua/releases/download/v${version}/stylua-macos-x86_64.zip",
                        aarch64 = "https://github.com/JohnnyMorganz/StyLua/releases/download/v${version}/stylua-macos-aarch64.zip",
                    },
                    windows = {
                        x86_64 = "https://github.com/JohnnyMorganz/StyLua/releases/download/v${version}/stylua-windows-x86_64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/JohnnyMorganz/StyLua/releases/download/v${version}/stylua-linux-${arch_alias}-musl.zip",
            ["latest"] = { ref = "2.6.0" },
            ["2.6.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "aarch64" },
                sha256 = {
                    x86_64 = "48ee7db28346f96f4bd545e190ab080a88a7b5a664e97649cf5d5c60426f402d",
                    aarch64 = "278495597e3827417f3af7b9ad38011ad4a5ec725503553160ab69b7301059bb",
                },
            },
        },
        macosx = {
            source = "https://github.com/JohnnyMorganz/StyLua/releases/download/v${version}/stylua-macos-${arch_alias}.zip",
            ["latest"] = { ref = "2.6.0" },
            ["2.6.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "aarch64" },
                sha256 = {
                    x86_64 = "90779aa873837b2dff8eb3361bd27950303914c24265a59cae0a0d0629d71585",
                    aarch64 = "dab9b66d340ca5ffc8225211f1dcf89b84783e09b8cbec8c518497eba81f3c42",
                },
            },
        },
        windows = {
            source = "https://github.com/JohnnyMorganz/StyLua/releases/download/v${version}/stylua-windows-x86_64.zip",
            ["latest"] = { ref = "2.6.0" },
            ["2.6.0"] = {
                sha256 = {
                    x86_64 = "fd13b4014e3b779c244bbc03f2c282e357f15bc526de6a6fa5ecbc447538313c",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.shell")
import("xim.pkgindex.payload")

local function is_windows()
    if os.getenv("OS") == "Windows_NT" then return true end
    local dir = tostring(pkginfo.install_dir() or "")
    return dir:match("^[A-Za-z]:") ~= nil or dir:find("\\", 1, true) ~= nil
end

local function executable()
    return is_windows() and "stylua.exe" or "stylua"
end

local function required_files()
    return { executable() }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then
        error("stylua: install_file is empty")
    end

    local dir = pkginfo.install_dir()
    if is_windows() then
        -- payload.unpack pins ZIP extraction to System32\\tar.exe, not PATH's GNU tar.
        payload.unpack{}
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({"unzip", "-q", "-o", archive, "-d", dir})
        shell.exec({"chmod", "0755", dir .. "/stylua"})
    end

    return payload.require(required_files())
end

function config()
    xvm.add("stylua", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("stylua")
    return true
end
