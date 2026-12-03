-- lua-language-server - Lua language server with diagnostics, completion, and navigation.
-- The official portable archives are flat: retain the whole runtime tree
-- (bin, script, meta, locale, and root-level runtime/license files) together.
package = {
    spec = "2",

    name = "lua-language-server",
    description = "Language server for Lua with diagnostics, completion, and navigation",
    homepage = "https://github.com/LuaLS/lua-language-server",
    authors = {"LuaLS contributors"},
    licenses = {"MIT"},
    repo = "https://github.com/LuaLS/lua-language-server",
    docs = "https://luals.github.io/",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"development", "language-server", "tools"},
    keywords = {"lua", "language-server", "lsp", "completion", "diagnostics"},

    programs = {"lua-language-server"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/LuaLS/lua-language-server/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/LuaLS/lua-language-server/releases/download/${version}/lua-language-server-${version}-linux-x64.tar.gz",
                            aarch64 = "https://github.com/LuaLS/lua-language-server/releases/download/${version}/lua-language-server-${version}-linux-arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/LuaLS/lua-language-server/releases/download/${version}/lua-language-server-${version}-darwin-x64.tar.gz",
                            aarch64 = "https://github.com/LuaLS/lua-language-server/releases/download/${version}/lua-language-server-${version}-darwin-arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/LuaLS/lua-language-server/releases/download/${version}/lua-language-server-${version}-win32-x64.zip",
                        },
                    },
                    required = true,
                },
            },
        },
    },

    xpm = {
        linux = {
            ["latest"] = { ref = "3.19.2" },
            ["3.19.2"] = {
                x86_64 = {
                    url = "https://github.com/LuaLS/lua-language-server/releases/download/3.19.2/lua-language-server-3.19.2-linux-x64.tar.gz",
                    sha256 = "93ad326b10f6c00911dd8c450fa098332dbd8f9f45d1052f5636a2d54479b947",
                },
                aarch64 = {
                    url = "https://github.com/LuaLS/lua-language-server/releases/download/3.19.2/lua-language-server-3.19.2-linux-arm64.tar.gz",
                    sha256 = "17b8e401a874440adeb649e5024c364f2bb9d15156c74a40e56d1ae9a1b2e4f2",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "3.19.2" },
            ["3.19.2"] = {
                x86_64 = {
                    url = "https://github.com/LuaLS/lua-language-server/releases/download/3.19.2/lua-language-server-3.19.2-darwin-x64.tar.gz",
                    sha256 = "6f2174ece5ec63bcd9d5b22b2c902445c1cd9045fafe48c62602448ebf4c09cc",
                },
                aarch64 = {
                    url = "https://github.com/LuaLS/lua-language-server/releases/download/3.19.2/lua-language-server-3.19.2-darwin-arm64.tar.gz",
                    sha256 = "79149584320a23bd5fcd5bc31f47a1975acd8a4560a0e89036bb1016fa61687f",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "3.19.2" },
            ["3.19.2"] = {
                x86_64 = {
                    url = "https://github.com/LuaLS/lua-language-server/releases/download/3.19.2/lua-language-server-3.19.2-win32-x64.zip",
                    sha256 = "4a3dc851b3b31e7b75a23f645d1ba4a2137579a55f5fa4edbb17a3e2a6254044",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local COMMON_FILES = {
    "bin/main.lua",
    "main.lua",
    "debugger.lua",
    "changelog.md",
    "LICENSE",
    "meta/template/package.lua",
    "locale/en-us/meta.lua",
    "meta/3rd/bee/library/bee/filesystem.lua",
    "script/proto/define.lua",
    "script/core/definition.lua",
    "locale/en-us/script.lua",
    "locale/en-us/setting.lua",
    "meta/template/basic.lua",
    "meta/3rd/bee/config.json",
    "script/config/config.lua",
}

local WINDOWS_FILES = {
    "bin/lua-language-server.exe",
    "bin/concrt140.dll",
    "bin/msvcp140.dll",
    "bin/msvcp140_1.dll",
    "bin/msvcp140_2.dll",
    "bin/msvcp140_atomic_wait.dll",
    "bin/msvcp140_codecvt_ids.dll",
    "bin/vcruntime140.dll",
    "bin/vcruntime140_1.dll",
    "bin/vcruntime140_threads.dll",
}

local function required_files(is_windows)
    local files = {}
    for _, file in ipairs(COMMON_FILES) do
        files[#files + 1] = file
    end
    if is_windows then
        for _, file in ipairs(WINDOWS_FILES) do
            files[#files + 1] = file
        end
    else
        files[#files + 1] = "bin/lua-language-server"
    end
    return files
end

function installed()
    local dir = pkginfo.install_dir()
    local is_windows = os.isfile(dir .. "/bin/lua-language-server.exe")
    return payload.present(required_files(is_windows))
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then
        error("lua-language-server: install_file is empty")
    end

    local dir = pkginfo.install_dir()
    local normalized = archive:gsub("\\", "/")
    local is_windows = normalized:match("%.zip$") ~= nil

    os.tryrm(dir)
    if is_windows then
        -- The shared helper pins Windows zip extraction to System32 tar.exe.
        payload.unpack{}
    else
        fs.mkdir_p(dir)
        system.exec(string.format([[tar -xzf "%s" -C "%s"]], normalized, dir))
        system.exec(string.format([[chmod +x "%s"]], dir .. "/bin/lua-language-server"))
    end

    payload.require(required_files(is_windows))
    return true
end

function config()
    xvm.add("lua-language-server", { bindir = pkginfo.install_dir() .. "/bin" })
    return true
end

function uninstall()
    xvm.remove("lua-language-server")
    return true
end
