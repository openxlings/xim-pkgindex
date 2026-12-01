-- Gotify v3.1.1 ships flat zip archives with the architecture-named server,
-- LICENSE (MIT for code/UI, CC-BY-4.0 for the logo), and licenses/.
-- The UI is embedded in the executable. Installation does not start a server
-- or create a database/config; users choose their working directory and env.
-- Linux amd64 is CGO-enabled: DT_NEEDED is libc.so.6 only (GLIBC_2.34
-- floor); SQLite is compiled in, not a separately loaded libsqlite3.
package = {
    spec = "2",
    name = "gotify",
    description = "Self-hosted server for sending and receiving push notifications",
    homepage = "https://gotify.net/",
    authors = {"Gotify contributors"},
    maintainers = {"gotify"},
    licenses = {"MIT", "CC-BY-4.0"},
    repo = "https://github.com/gotify/server",
    docs = "https://gotify.net/docs/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "tools"},
    keywords = {"gotify", "notifications", "push", "server"},
    programs = {"gotify"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/gotify/server/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/gotify/server/releases/download/${tag}/gotify-linux-amd64.zip",
                            aarch64 = "https://github.com/gotify/server/releases/download/${tag}/gotify-linux-arm64.zip",
                        },
                        windows = {
                            x86_64 = "https://github.com/gotify/server/releases/download/${tag}/gotify-windows-amd64.exe.zip",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/gotify/server/releases/download/v${version}/gotify-linux-${arch_alias}.zip",
            deps = {
                runtime = { "xim:glibc@>=2.34" },
                build = { "xim:patchelf@0.19.3" },
            },
            ["latest"] = { ref = "3.1.1" },
            ["3.1.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "d452faad071981d191d5c95f70d0f9520dc2ef2336b2b03055e12cfabfbae2d2",
                    aarch64 = "742ca7e0dd63b0902b7fb01552bd37f4df4d3bb66ced583144faff90a3e76901",
                },
            },
        },
        windows = {
            source = "https://github.com/gotify/server/releases/download/v${version}/gotify-windows-${arch_alias}.exe.zip",
            ["latest"] = { ref = "3.1.1" },
            ["3.1.1"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "dea4183870bff3fecbc158aebb12a4a9ed69be9da18d1ba6a5d3490ae530bbb1",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

local function required_files(exe)
    return { exe, "LICENSE" }
end

function installed()
    return payload.present(required_files("gotify"))
        or payload.present(required_files("gotify.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    local name = assert(archive:gsub("\\", "/"):match("([^/]+)$"), "gotify: install_file is empty")
    local original = name:gsub("%.zip$", "")
    local is_win = name:match("%-windows%-") ~= nil
    local exe = is_win and "gotify.exe" or "gotify"
    local dir = pkginfo.install_dir()

    if is_win then
        payload.unpack{}
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({ "unzip", "-q", "-o", archive, "-d", dir })
    end
    payload.require(required_files(original))
    os.mv(dir .. "/" .. original, dir .. "/" .. exe)
    if not is_win then shell.exec({ "chmod", "+x", dir .. "/" .. exe }) end
    return payload.require(required_files(exe))
end

function config()
    xvm.add("gotify", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("gotify")
    return true
end
