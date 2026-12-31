-- The Linux archive contains its own GTK and glibc runtime.
-- Register its top-level launcher, which runs the ELF with the matching
-- bundled loader and locates HuxerUI resources; do not invoke bin/paniterm directly.
local releases = "https://github.com/Paniterm/Paniterm/releases/download/v0.2.7/"

package = {
    spec = "2",
    name = "paniterm",
    namespace = "paniterm",
    description = "Cross-platform desktop SSH and terminal client",
    homepage = "https://github.com/Paniterm/Paniterm",
    repo = "https://github.com/Paniterm/Paniterm",
    docs = "https://github.com/Paniterm/Paniterm#readme",
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "dev",
    categories = {"app", "network", "tools"},
    keywords = {"ssh", "terminal", "huxerui"},
    programs = {},
    xvm_enable = true,
    xpm = {
        linux = {
            ["latest"] = { ref = "0.2.10" },
            ["0.2.10"] = {
                x86_64 = {
                    url = "https://github.com/Paniterm/Paniterm/releases/download/v0.2.10/paniterm-0.2.10-linux-x86_64.tar.gz",
                    sha256 = "6d02bb9c7801e6377485057ffd072a8c78030135d988fda6249e6be301f3c378",
                },
            },
            ["0.2.9"] = {
                x86_64 = {
                    url = "https://github.com/Paniterm/Paniterm/releases/download/v0.2.9/paniterm-0.2.9-linux-x86_64.tar.gz",
                    sha256 = "80154e8bd803ec050d730803df62054eb33f19d8f451a4253afe52e743aa33c0",
                },
            },
            ["0.2.7"] = {
                x86_64 = {
                    url = releases .. "paniterm-0.2.7-linux-x86_64.tar.gz",
                    sha256 = "3dc92c8278c9c7e2f24b5b0313b8d9c6fc7834400326000141bb35bfca709b7a",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "0.2.10" },
            ["0.2.10"] = {
                aarch64 = {
                    url = "https://github.com/Paniterm/Paniterm/releases/download/v0.2.10/paniterm-0.2.10-macos-arm64.dmg",
                    sha256 = "b0747b8ae67d2f14c4e7b4b0e7c4cee0e75ed25def036c1545b41fb67dedba62",
                },
            },
            ["0.2.9"] = {
                aarch64 = {
                    url = "https://github.com/Paniterm/Paniterm/releases/download/v0.2.9/paniterm-0.2.9-macos-arm64.dmg",
                    sha256 = "3a4fea33618d6c4c184a3b8bfcf4cdef07c50d25bad3be97c5c8fc0e4d36ae9f",
                },
            },
            ["0.2.7"] = {
                aarch64 = {
                    url = releases .. "paniterm-0.2.7-macos-arm64.dmg",
                    sha256 = "ecddb1f65d118f977ea10c71c0c039a8a33926296f913d280ba7d36a6cb432b6",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "0.2.10" },
            ["0.2.10"] = {
                x86_64 = {
                    url = "https://github.com/Paniterm/Paniterm/releases/download/v0.2.10/paniterm-0.2.10-windows-x86_64.zip",
                    sha256 = "855f7d237cdcd9d3912e8ef0d7882be5b89fdfc46a393e5bfcb766c83c090094",
                },
            },
            ["0.2.9"] = {
                x86_64 = {
                    url = "https://github.com/Paniterm/Paniterm/releases/download/v0.2.9/paniterm-0.2.9-windows-x86_64.zip",
                    sha256 = "c44e7ab9968c4a352dd20d30e529e9627cefe2e70f66a4aef969f71062d35c9a",
                },
            },
            ["0.2.7"] = {
                x86_64 = {
                    url = releases .. "paniterm-0.2.7-windows-x86_64.zip",
                    sha256 = "f7621b8c201fa190df614032692fa5ef24990f9ced6541707d00b006f42e8107",
                },
            },
        },
    },
}

import("xim.libxpkg.elfpatch")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.libxpkg.fs")
import("xim.pkgindex.payload")

local bundle = "Paniterm.app"
local mac_bin = bundle .. "/Contents/MacOS"

local function quote(s)
    return "'" .. s:gsub("'", "'\\''") .. "'"
end

local function required()
    if is_host("macosx") then
        return { mac_bin .. "/paniterm", bundle .. "/Contents/Info.plist" }
    elseif is_host("windows") then
        return { "paniterm.exe", "paniterm.resources/huxerui/resources.bin", "NOTICE" }
    end
    return {
        "paniterm", "bin/paniterm", "lib/ld-linux-x86-64.so.2",
        "lib/libc.so.6", "bin/paniterm.resources/huxerui/resources.bin", "NOTICE",
    }
end

function installed()
    return payload.present(required())
end

function install()
    local dir = pkginfo.install_dir()
    if is_host("macosx") then
        local mount = dir .. "/.mount"
        os.mkdir(dir)
        os.mkdir(mount)
        system.exec("/usr/bin/hdiutil attach -readonly -nobrowse -mountpoint "
            .. quote(mount) .. " " .. quote(pkginfo.install_file()))
        local ok, err = pcall(function()
            -- The release job verifies the image holds exactly one app.
            system.exec("set -- " .. quote(mount) .. "/*.app; "
                .. '[ "$#" -eq 1 ] && [ -d "$1" ] && /usr/bin/ditto "$1" '
                .. quote(dir .. "/" .. bundle))
        end)
        system.exec("/usr/bin/hdiutil detach " .. quote(mount))
        os.tryrm(mount)
        if not ok then error(err) end
    else
        local arch = is_host("windows") and "windows-x86_64" or "linux-x86_64"
        payload.unpack{ extracted = "paniterm-" .. pkginfo.version() .. "-" .. arch, strip = 1 }
    end
    payload.require(required())
    if is_host("linux") then
        fs.chmod(dir .. "/paniterm", "+x")
        -- The archived ELFs name the CI runner's glibc interpreter.
        -- Match the bundled libc and loader without changing the launcher.
        local loader = dir .. "/lib/ld-linux-x86-64.so.2"
        for _, rel in ipairs({"/bin/paniterm", "/lib/libc.so.6"}) do
            elfpatch.set_interpreter(dir .. rel, loader)
        end
    end
    return true
end

function config()
    local dir = pkginfo.install_dir()
    if is_host("macosx") then dir = dir .. "/" .. mac_bin end
    xvm.add(package.name, { bindir = dir, alias = is_host("windows") and "paniterm.exe" or nil })
    return true
end

function uninstall()
    xvm.remove(package.name)
    return true
end
