-- Lua's interpreter as one image of openkal: the same file starts on Linux, macOS, Windows and a system that starts
-- images itself (docs/14-openkal-programs.md). Built by tools/res/build.sh (`lua`) from lua.org's release.
package = {
    spec = "3",
    name = "lua",
    description = "Lua, a small embeddable scripting language: its interpreter",
    homepage = "https://www.lua.org",
    authors = {"Roberto Ierusalimschy", "Luiz Henrique de Figueiredo", "Waldemar Celes"},
    maintainers = {"Lua.org, PUC-Rio"},
    licenses = {"MIT"},
    repo = "https://github.com/lua/lua",
    docs = "https://www.lua.org/manual/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"language", "interpreter", "openkal"},
    keywords = {"lua", "script", "interpreter", "openkal"},
    programs = {"lua"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/lua/releases",
            resources = {
                GLOBAL = {
                    url = { openkal = "https://github.com/xlings-res/lua/releases/download/${version}/lua-${version}.okb" },
                    required = true,
                },
                CN = {
                    url = { openkal = "https://gitcode.com/xlings-res/lua/releases/download/${version}/lua-${version}.okb" },
                    required = true,
                },
            },
            verify = "sha256-sidecar",
        },
    },

    xpm = {
        openkal = {
            deps = { runner = "xim:okrun@>=0.10.0" },
            ["latest"] = { ref = "5.5.1" },
            ["5.5.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/lua/releases/download/5.5.1/lua-5.5.1.okb",
                    CN     = "https://gitcode.com/xlings-res/lua/releases/download/5.5.1/lua-5.5.1.okb",
                },
                sha256 = { x86_64 = "91781443f195db7d21eac16c915e5bbbe5ea0ecb9b530911c8228e886f3e3cb6", aarch64 = "91781443f195db7d21eac16c915e5bbbe5ea0ecb9b530911c8228e886f3e3cb6" },
            },
            ["5.4.9"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/lua/releases/download/5.4.9/lua-5.4.9.okb",
                    CN     = "https://gitcode.com/xlings-res/lua/releases/download/5.4.9/lua-5.4.9.okb",
                },
                sha256 = { x86_64 = "574ab2c32be6cd437b56d0f184a1d528ef566a6379924694a1fd9ad2f5b8afc2", aarch64 = "574ab2c32be6cd437b56d0f184a1d528ef566a6379924694a1fd9ad2f5b8afc2" },
            },
        },
        linux   = { inherits = "openkal", deps = {"xim:okrun@>=0.10.0"} },
        macosx  = { inherits = "openkal", deps = {"xim:okrun@>=0.10.0"} },
        windows = { inherits = "openkal", deps = {"xim:okrun@>=0.10.0"} },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")

-- The download is the payload: the image lies in it under its released name (xpkg 5.2).
function config()
    xvm.add("lua", { file = "lua-" .. pkginfo.version() .. ".okb", format = "ok" })
    return true
end

function uninstall()
    xvm.remove("lua")
    return true
end
