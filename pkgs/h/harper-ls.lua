-- Official v3.3.0 archives contain only harper-ls (harper-ls.exe on Windows).
-- Linux musl binaries have no ELF interpreter or DT_NEEDED libraries.
-- Windows imports VCRUNTIME140.dll; install the declared CRT app-local.
package = {
    spec = "2",
    name = "harper-ls",
    description = "Local English grammar-checking language server",
    homepage = "https://writewithharper.com",
    repo = "https://github.com/Automattic/harper",
    docs = "https://writewithharper.com/docs/integrations/language-server",
    authors = {"Automattic", "Elijah Potter"},
    licenses = {"Apache-2.0"},
    type = "package",
    status = "stable",
    categories = {"development", "tools"},
    keywords = {"grammar", "english", "lsp", "language-server", "harper"},
    archs = {"x86_64", "aarch64"},
    programs = {"harper-ls"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/Automattic/harper/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/Automattic/harper/releases/download/${tag}/harper-ls-x86_64-unknown-linux-musl.tar.gz",
                            aarch64 = "https://github.com/Automattic/harper/releases/download/${tag}/harper-ls-aarch64-unknown-linux-musl.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/Automattic/harper/releases/download/${tag}/harper-ls-x86_64-apple-darwin.tar.gz",
                            aarch64 = "https://github.com/Automattic/harper/releases/download/${tag}/harper-ls-aarch64-apple-darwin.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/Automattic/harper/releases/download/${tag}/harper-ls-x86_64-pc-windows-msvc.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/Automattic/harper/releases/download/v${version}/harper-ls-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "3.3.0" },
            ["3.3.0"] = {
                sha256 = {
                    x86_64 = "45e35a06952636caebc3145601574f446c0e9e536ee441f42ba73cd3ce8f5855",
                    aarch64 = "0707f4a687f97fa6770b28275cfe494e3a5f824783e32f9d6c1f49a35beb0064",
                },
            },
        },
        macosx = {
            source = "https://github.com/Automattic/harper/releases/download/v${version}/harper-ls-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "3.3.0" },
            ["3.3.0"] = {
                sha256 = {
                    x86_64 = "871a6116635ca37020de2d48a907f637a40355d97641dc56511fa5f85a65988d",
                    aarch64 = "bd640c5a1e80f61e602b9cde6c40d29612ce791528ae5081fbfd80a57308cd9f",
                },
            },
        },
        windows = {
            source = "https://github.com/Automattic/harper/releases/download/v${version}/harper-ls-${arch}-pc-windows-msvc.zip",
            deps = { runtime = { "xim:vcruntime" } },
            ["latest"] = { ref = "3.3.0" },
            ["3.3.0"] = {
                sha256 = {
                    x86_64 = "4c9a825db4ec859c853e0a0d3116579298d96fbb3229f64923c6f99f95e39535",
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

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    local normalized = archive:gsub("\\", "/")
    local parent = normalized:match("^(.*)/[^/]+$") or "."
    local windows = normalized:match("%.zip$") ~= nil
    local exe = windows and "harper-ls.exe" or "harper-ls"

    if windows then
        payload.unpack{}
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                           "harper-ls: xim:vcruntime payload directory is missing")
        payload.require({ exe })
        local files = fs.files(crt .. "/bin") or {}
        assert(#files > 0, "harper-ls: xim:vcruntime contains no runtime DLLs")
        local copied = {}
        for _, dll in ipairs(files) do
            os.cp(dll, dir)
            copied[#copied + 1] = dll:gsub("\\", "/"):match("([^/]+)$")
        end
        payload.require(copied)
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        if os.isfile(archive) then
            shell.exec({ "tar", "-xzf", archive, "-C", dir })
        elseif os.isfile(parent .. "/" .. exe) then
            os.mv(parent .. "/" .. exe, dir .. "/" .. exe)
        else
            error("harper-ls: missing archive " .. archive .. " and extracted " .. parent .. "/" .. exe)
        end
        payload.require({ exe })
        shell.exec({ "chmod", "+x", dir .. "/" .. exe })
    end
    return true
end

function config()
    xvm.add("harper-ls", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("harper-ls")
    return true
end
