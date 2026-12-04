-- Microsoft Edit -- a small, fast terminal text editor.
-- Official release assets verified against the v2.0.0 GitHub release API
-- digests. Upstream publishes Linux x86_64/aarch64, macOS aarch64, and
-- Windows x86_64/aarch64 binaries; no macOS x86_64 asset is available.

package = {
    spec = "2",

    name = "edit",
    description = "A small, fast terminal text editor",
    homepage = "https://github.com/microsoft/edit",
    maintainers = {"microsoft"},
    licenses = {"MIT"},
    repo = "https://github.com/microsoft/edit",
    docs = "https://github.com/microsoft/edit#readme",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"editor", "cli", "tools"},
    keywords = {"edit", "text-editor", "terminal", "microsoft"},

    programs = {"edit"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/microsoft/edit/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/microsoft/edit/releases/download/v${version}/edit-${version}-x86_64-linux-gnu.tar.gz",
                            aarch64 = "https://github.com/microsoft/edit/releases/download/v${version}/edit-${version}-aarch64-linux-gnu.tar.gz",
                        },
                        macosx = {
                            aarch64 = "https://github.com/microsoft/edit/releases/download/v${version}/edit-${version}-aarch64-apple-darwin.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/microsoft/edit/releases/download/v${version}/edit-${version}-x86_64-windows.zip",
                            aarch64 = "https://github.com/microsoft/edit/releases/download/v${version}/edit-${version}-aarch64-windows.zip",
                        },
                    },
                    required = true,
                },
            },
        },
    },

    xpm = {
        linux = {
            ["latest"] = { ref = "2.0.0" },
            ["2.0.0"] = {
                x86_64 = {
                    url = "https://github.com/microsoft/edit/releases/download/v2.0.0/edit-2.0.0-x86_64-linux-gnu.tar.gz",
                    sha256 = "7854d477e73e7b94cd02f35959eea778a4d8408f6ffc657644ae1a715124786c",
                },
                aarch64 = {
                    url = "https://github.com/microsoft/edit/releases/download/v2.0.0/edit-2.0.0-aarch64-linux-gnu.tar.gz",
                    sha256 = "b39f0b128d29d4c00f32a416c515f2c7758e0ec8d7457ee10b948e7b76636da4",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "2.0.0" },
            ["2.0.0"] = {
                aarch64 = {
                    url = "https://github.com/microsoft/edit/releases/download/v2.0.0/edit-2.0.0-aarch64-apple-darwin.tar.gz",
                    sha256 = "00093500243fa0cda3f3e90f3798943db22f09f9c4ec457360964aa337ca192c",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "2.0.0" },
            ["2.0.0"] = {
                x86_64 = {
                    url = "https://github.com/microsoft/edit/releases/download/v2.0.0/edit-2.0.0-x86_64-windows.zip",
                    sha256 = "97b8f2c667faea8f211af5f9c879602949164911d74d16f540bbe31ad46c14cb",
                },
                aarch64 = {
                    url = "https://github.com/microsoft/edit/releases/download/v2.0.0/edit-2.0.0-aarch64-windows.zip",
                    sha256 = "074012a4fa080391407d4e9963d3463cd24da007729f915490362e48061d2488",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function is_windows()
    if os.getenv("OS") == "Windows_NT" then return true end
    local dir = tostring(pkginfo.install_dir() or "")
    if dir:match("^[A-Za-z]:") or dir:find("\\", 1, true) then return true end
    local archive = tostring(pkginfo.install_file() or "")
    return archive:match("%.zip$") ~= nil
end

local function exe_name()
    return is_windows() and "edit.exe" or "edit"
end

function installed()
    return os.isfile(pkginfo.install_dir() .. "/" .. exe_name())
end

function install()
    local dir = pkginfo.install_dir()
    local archive = tostring(pkginfo.install_file() or "")
    local normalized = archive:gsub("\\", "/")
    local windows = is_windows()
    local exe = windows and "edit.exe" or "edit"

    if windows then
        -- The official zip has one enclosing directory; strip it while using
        -- the shared helper's absolute System32 tar path on Windows.
        payload.unpack{ strip = 1 }
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        local parent = normalized:match("^(.*)/[^/]+$") or "."
        local moved = false
        for _, src in ipairs({ parent .. "/" .. exe, exe }) do
            if os.isfile(src) then
                os.mv(src, dir .. "/" .. exe)
                moved = true
                break
            end
        end
        if not moved then
            error("edit executable is missing from the extracted release archive")
        end
    end

    if not os.isfile(dir .. "/" .. exe) then
        error("edit executable is missing after install in " .. dir)
    end
    return true
end

function config()
    xvm.add("edit", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("edit")
    return true
end
