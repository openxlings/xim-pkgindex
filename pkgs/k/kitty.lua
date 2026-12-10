-- Kitty: GPU-accelerated terminal emulator and its `kitten` CLI.
--
-- Verified against the official v0.51.1 GitHub release assets and API SHA-256
-- digests. Linux archives provide bin/kitty, bin/kitten, lib/ and share/;
-- the macOS DMG contains a universal kitty.app with both executables.
package = {
    spec = "2",
    name = "kitty",
    description = "GPU-accelerated terminal emulator",
    homepage = "https://sw.kovidgoyal.net/kitty/",
    repo = "https://github.com/kovidgoyal/kitty",
    docs = "https://sw.kovidgoyal.net/kitty/",
    authors = {"Kovid Goyal"},
    licenses = {"GPL-3.0-or-later"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"terminal", "tools"},
    keywords = {"kitty", "terminal", "kitten", "gpu"},
    programs = {"kitty", "kitten"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/kovidgoyal/kitty/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/kovidgoyal/kitty/releases/download/${tag}/kitty-${version}-x86_64.txz",
                            aarch64 = "https://github.com/kovidgoyal/kitty/releases/download/${tag}/kitty-${version}-arm64.txz",
                        },
                        macosx = "https://github.com/kovidgoyal/kitty/releases/download/${tag}/kitty-${version}.dmg",
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/kovidgoyal/kitty/releases/download/v${version}/kitty-${version}-${arch_alias}.txz",
            ["latest"] = { ref = "0.51.1" },
            ["0.51.1"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "d309be978f017dbdcccae175d281092fefe7c8bc64478fa620581604ab0b53c0",
                    aarch64 = "9c3e8e38a5068c511e3a94e065cbd2c5af4922d76d2d205d5084018e8572648d",
                },
            },
        },
        macosx = {
            source = "https://github.com/kovidgoyal/kitty/releases/download/v${version}/kitty-${version}.dmg",
            ["latest"] = { ref = "0.51.1" },
            ["0.51.1"] = {
                sha256 = "7a1c492103d7e5ff825351bdda1833bdf6f95d33da9e1ae22e52f61cc5ec013e",
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.pkgindex.shell")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local LINUX_FILES = {"bin/kitty", "bin/kitten", "lib/kitty/logo/kitty.png"}
local MACOS_FILES = {
    "kitty.app/Contents/MacOS/kitty",
    "kitty.app/Contents/MacOS/kitten",
    "kitty.app/Contents/Info.plist",
}

local function release_parent(file)
    return file:gsub("\\", "/"):match("^(.*)/[^/]+$") or "."
end

local function move_linux_tree(source, destination)
    for _, entry in ipairs({"bin", "lib", "share"}) do
        local from = source == "." and entry or (source .. "/" .. entry)
        if os.isdir(from) then
            os.mv(from, destination .. "/" .. entry)
        end
    end
end

local function install_macos_dmg(archive, destination)
    local parent = release_parent(archive)
    local app = parent .. "/kitty.app"
    if not os.isdir(app) then
        app = "kitty.app"
    end
    if os.isdir(app) then
        shell.exec({"ditto", app, destination .. "/kitty.app"})
        return
    end
    if not os.isfile(archive) then
        error("kitty: DMG and extracted kitty.app are both missing: " .. archive)
    end

    -- Mount only inside the package payload, copy the signed bundle, and
    -- always attempt detach before returning. No /Applications or user config.
    local mount = destination .. "/.mount"
    fs.mkdir_p(mount)
    local attach = shell.join({"hdiutil", "attach", "-nobrowse", "-readonly", "-mountpoint", mount, archive})
    local copy = shell.join({"ditto", mount .. "/kitty.app", destination .. "/kitty.app"})
    local detach = shell.join({"hdiutil", "detach", "-quiet", mount})
    local script = attach .. " && " .. copy .. "; status=$?; " .. detach
        .. "; detach_status=$?; if [ $status -ne 0 ]; then exit $status; fi; exit $detach_status"
    shell.exec({"sh", "-c", script})
    os.tryrm(mount)
end

function installed()
    return payload.present(LINUX_FILES) or payload.present(MACOS_FILES)
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then
        error("kitty: install_file is empty")
    end

    local normalized = archive:gsub("\\", "/")
    local destination = pkginfo.install_dir()
    os.tryrm(destination)
    fs.mkdir_p(destination)

    if normalized:match("%.txz$") then
        if os.isfile(archive) then
            shell.exec({"tar", "-xJf", archive, "-C", destination})
        else
            local parent = release_parent(archive)
            local source = os.isdir(parent .. "/bin") and parent or "."
            if not os.isdir(source == "." and "bin" or (source .. "/bin")) then
                error("kitty: archive and extracted Linux payload are both missing: " .. archive)
            end
            move_linux_tree(source, destination)
        end
        payload.require(LINUX_FILES)
    elseif normalized:match("%.dmg$") then
        install_macos_dmg(archive, destination)
        payload.require(MACOS_FILES)
    else
        error("kitty: unsupported release asset: " .. archive)
    end
    return true
end

function config()
    local dir = pkginfo.install_dir()
    local bindir = os.isfile(dir .. "/bin/kitty") and dir .. "/bin"
        or (dir .. "/kitty.app/Contents/MacOS")
    if not os.isfile(bindir .. "/kitty") or not os.isfile(bindir .. "/kitten") then
        error("kitty: expected kitty and kitten executables are missing from " .. bindir)
    end
    xvm.add("kitty", { bindir = bindir })
    xvm.add("kitten", { bindir = bindir })
    return true
end

function uninstall()
    xvm.remove("kitty")
    xvm.remove("kitten")
    return true
end
