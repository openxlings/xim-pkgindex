-- Upstream's Linux archive contains cb plus dlopen-loaded X11/Wayland helpers.
-- Keep the complete payload; no upstream installer or desktop registration runs.
-- Linux ARM needs ALSA/X11 runtimes not yet packaged for that architecture.
-- macOS hard-codes Homebrew's libcrypto.3.dylib; Windows omits libcrypto-1_1-x64.dll.
package = {
    spec = "2",
    name = "clipboard",
    description = "Copy and paste text, files, and binary data from the terminal",
    homepage = "https://getclipboard.app",
    repo = "https://github.com/Slackadays/Clipboard",
    docs = "https://github.com/Slackadays/Clipboard/wiki",
    authors = { "Jackson Huff", "Clipboard contributors" },
    licenses = { "GPL-3.0-or-later" },
    type = "package",
    archs = { "x86_64" },
    status = "stable",
    categories = { "tools" },
    keywords = { "clipboard", "copy", "paste", "cb" },
    programs = { "clipboard", "cb" },
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/Slackadays/Clipboard/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/Slackadays/Clipboard/releases/download/${tag}/clipboard-linux-amd64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        source = "https://github.com/Slackadays/Clipboard/releases/download/${version}/clipboard-linux-amd64.zip",
        linux = {
            deps = {
                runtime = {
                    "xim:glibc@>=2.39", "xim:gcc-runtime@>=15.1.0",
                    "xim:openssl@>=3.1.5", "xim:alsa-lib@>=1.2.11",
                    "xim:libX11@>=1.8.10", "xim:wayland@>=1.23.1",
                },
                build = { "xim:7zip@26.02", "xim:patchelf@0.18.0" },
            },
            -- cb dlopens these helpers by SONAME, not by absolute filename.
            exports = { runtime = { libdirs = { "lib" } } },
            ["latest"] = { ref = "0.10.0" },
            ["0.10.0"] = {
                sha256 = {
                    x86_64 = "23a654c05aee16a0945eb933d5466122c38bdbc9aa39f6dd168d25bf51591441",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.selfcontain")

local files = { "bin/cb", "lib/libcbx11.so", "lib/libcbwayland.so", "lib/libgui.a" }

local function quote(value)
    return "'" .. value:gsub("'", "'\\''") .. "'"
end

function installed()
    return payload.present(files)
end

function install()
    local dir = pkginfo.install_dir()
    local archive = pkginfo.install_file()
    local unpacker = assert(pkginfo.build_dep("7zip"), "clipboard: missing 7zip build dependency")
    os.tryrm(dir)
    fs.mkdir_p(dir)
    system.exec(quote(unpacker.path .. "/7zz") .. " x -y " .. quote(archive) .. " -o" .. quote(dir))
    payload.require(files)
    system.exec("chmod 0755 " .. quote(dir .. "/bin/cb"))
    selfcontain.seal(dir, { "bin", "lib" })
    return payload.require(files)
end

function config()
    local bindir = pkginfo.install_dir() .. "/bin"
    xvm.add("clipboard", { bindir = bindir, alias = "cb" })
    xvm.add("cb", { bindir = bindir, binding = "clipboard@" .. pkginfo.version() })
    return true
end

function uninstall()
    xvm.remove("cb")
    xvm.remove("clipboard")
    return true
end
