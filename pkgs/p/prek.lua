-- Official standalone release archives; no installer or Git hook setup is run.
-- Running hooks requires external Git. macOS archives are not declared until
-- xim:git has a macOS provider; Windows ARM64 also lacks an ARM64 CRT provider.
package = {
    spec = "2",
    name = "prek",
    description = "Fast pre-commit-compatible Git hook runner written in Rust",
    homepage = "https://prek.j178.dev/",
    repo = "https://github.com/j178/prek",
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "development"},
    keywords = {"git", "hooks", "pre-commit", "rust"},
    programs = {"prek"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/j178/prek/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/j178/prek/releases/download/${tag}/prek-x86_64-unknown-linux-musl.tar.gz",
                        aarch64 = "https://github.com/j178/prek/releases/download/${tag}/prek-aarch64-unknown-linux-musl.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/j178/prek/releases/download/${tag}/prek-x86_64-pc-windows-msvc.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/j178/prek/releases/download/v${version}/prek-${arch}-unknown-linux-musl.tar.gz",
            deps = { runtime = {"xim:git"} },
            ["latest"] = { ref = "0.6.0" },
            ["0.5.12"] = {
                sha256 = {
                    x86_64 = "5296788a63b9aea32ffadf2339b555a2ec2df72d49fbb77966e282fe1aedb5f7",
                    aarch64 = "254fd9421672e778b88f017d33dc419c8d3a1c878d31e16603031ea08b7b8a14",
                },
            },
            ["0.6.0"] = {
                x86_64 = {
                    url = "https://github.com/j178/prek/releases/download/v0.6.0/prek-x86_64-unknown-linux-musl.tar.gz",
                    sha256 = "a36fc9f902deb1498a72075e37e074ee27139a9a40fc57dc4b308546fb5267e8",
                },
                aarch64 = {
                    url = "https://github.com/j178/prek/releases/download/v0.6.0/prek-aarch64-unknown-linux-musl.tar.gz",
                    sha256 = "a9cb4fc96bc37ac07a3b6386bf17355218ba9496626b4e40d5d9b71e3ef20258",
                },
            },
        },
        windows = {
            archs = {"x86_64"},
            deps = { runtime = {"xim:git", "xim:vcruntime"} },
            source = "https://github.com/j178/prek/releases/download/v${version}/prek-${arch}-pc-windows-msvc.zip",
            ["latest"] = { ref = "0.6.0" },
            ["0.5.12"] = {
                sha256 = {
                    x86_64 = "c077339127e07fea07d645ee25b007e454527b45aa9af1671d7644ce20481c21",
                },
            },
            ["0.6.0"] = {
                x86_64 = {
                    url = "https://github.com/j178/prek/releases/download/v0.6.0/prek-x86_64-pc-windows-msvc.zip",
                    sha256 = "185e983e212a567a0dba11a1dbca10a8b8d7ac007c7bd344a2d2448fb3240ba4",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

-- The runtime provider owns its DLL names; consumers assert the complete set
-- it supplies rather than maintaining a second hard-coded runtime inventory.
local function windows_files()
    local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                       "prek: xim:vcruntime payload directory is missing")
    local files = {"prek.exe"}
    for _, dll in ipairs(fs.files(crt .. "/bin") or {}) do
        files[#files + 1] = assert(dll:gsub("\\", "/"):match("([^/]+)$"))
    end
    assert(#files > 1, "prek: xim:vcruntime payload has no runtime files")
    return files
end

function installed()
    if os.isfile(pkginfo.install_dir() .. "/prek.exe") then
        return payload.present(windows_files())
    end
    return payload.present({"prek"})
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local is_windows = archive:match("%.zip$") ~= nil
    local stem = (archive:match("([^/]+)$") or ""):gsub("%.tar%.gz$", "")
    payload.unpack{ extracted = not is_windows and stem or nil }
    if is_windows then
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                           "prek: xim:vcruntime payload directory is missing")
        for _, dll in ipairs(fs.files(crt .. "/bin") or {}) do
            os.cp(dll, pkginfo.install_dir())
        end
        payload.require(windows_files())
    else
        payload.require({"prek"})
    end
    return true
end

function config()
    xvm.add("prek", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("prek")
    return true
end
