-- Rivulo's portable archives keep its separately shipped aria2-next engine
-- and notices together. Do not install the browser extension or native host
-- registration as a package side effect.
local source = "https://github.com/FarnaHerry/rivulo/releases/download/"

package = {
    spec = "2",
    name = "rivulo",
    namespace = "farnaherry",
    description = "Native desktop download manager with browser handoff and a headless queue",
    homepage = "https://github.com/FarnaHerry/rivulo",
    repo = "https://github.com/FarnaHerry/rivulo",
    docs = "https://github.com/FarnaHerry/rivulo#readme",
    authors = {"FarnaHerry"},
    maintainers = {"FarnaHerry"},
    licenses = {"MIT"}, -- The separate aria2-next engine retains its GPL notices.
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "dev",
    categories = {"app", "download", "tools"},
    keywords = {"downloader", "aria2", "huxerui", "gui"},
    programs = {},
    xvm_enable = true,

    xpm = {
        linux = {
            deps = {
                runtime = {
                    "xim:glibc@>=2.38",
                    "xim:gcc-runtime@>=15.1.0",
                    "xim:gtk4@>=4.16",
                    "xim:pango@>=1.52",
                    "xim:gdk-pixbuf@>=2.44",
                    "xim:cairo@>=1.18.4",
                    "xim:graphene@>=1.10",
                    "xim:libepoxy@>=1.5",
                    "xim:fontconfig@>=2.15",
                    "xim:libsoup@>=3.0",
                    "xim:glib@>=2.88",
                    "xim:libX11@>=1.8",
                    "xim:harfbuzz@>=14.4.0",
                    "xim:freetype@>=2.13.2",
                    "xim:vulkan-loader@>=1.4.313",
                },
            },
            ["latest"] = { ref = "0.1.4" },
            ["0.1.4"] = {
                x86_64 = {
                    url = source .. "v0.1.4/Rivulo-0.1.4-linux-x86_64.tar.gz",
                    sha256 = "8bd92ed66f6a004d8b8621d262eb1ed22ef0d54bb42e7c77bf81a51a851be5e5",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "0.1.4" },
            ["0.1.4"] = {
                aarch64 = {
                    url = source .. "v0.1.4/Rivulo-0.1.4-macos-arm64.zip",
                    sha256 = "de96213e2ec0cd924b2c1037ea5e46f624a15331a31aea9224d8b03b5f61f3bf",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "0.1.4" },
            ["0.1.4"] = {
                x86_64 = {
                    url = source .. "v0.1.4/Rivulo-0.1.4-windows-x86_64.zip",
                    sha256 = "cb29ee583e3e285662e737c364b36d6a732a97efcbc1c7ca41f3eafdf833b0c5",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.libxpkg.fs")
import("xim.pkgindex.payload")

local macos_prefix = "Rivulo.app/Contents/MacOS"

local function files()
    if is_host("macosx") then
        return {
            macos_prefix .. "/rivulo",
            macos_prefix .. "/engines/aria2-next",
            "Rivulo.app/Contents/Info.plist",
        }
    end
    local suffix = is_host("windows") and ".exe" or ""
    return { "rivulo" .. suffix, "engines/aria2-next" .. suffix, "THIRD-PARTY-NOTICES.md" }
end

function installed()
    return payload.present(files())
end

function install()
    local dir = pkginfo.install_dir()
    if is_host("macosx") then
        local parent = path.directory(pkginfo.install_file())
        os.tryrm(dir)
        os.mkdir(dir)
        os.mv(path.join(parent, "Rivulo.app"), path.join(dir, "Rivulo.app"))
    else
        payload.unpack{ extracted = "Rivulo", strip = 1 }
    end
    payload.require(files())

    if not is_host("windows") then
        local bin = is_host("macosx") and path.join(dir, macos_prefix) or dir
        fs.chmod(path.join(bin, "rivulo"), "+x")
        fs.chmod(path.join(bin, "engines", "aria2-next"), "+x")
    end
    return true
end

function config()
    local dir = pkginfo.install_dir()
    if is_host("macosx") then
        dir = path.join(dir, macos_prefix)
    end
    xvm.add(package.name, { bindir = dir, alias = is_host("windows") and "rivulo.exe" or nil })
    return true
end

function uninstall()
    xvm.remove(package.name)
    return true
end
