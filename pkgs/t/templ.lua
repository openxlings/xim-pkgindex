-- Official portable archives: install only the compiler and upstream documentation.
-- No Go toolchain, user configuration, shell integration, or services are installed.
package = {
    spec = "2",
    name = "templ",
    description = "Compile type-safe Go HTML templates into Go code",
    homepage = "https://templ.guide",
    authors = {"Adrian Hesketh and contributors"},
    maintainers = {"a-h"},
    licenses = {"MIT"},
    repo = "https://github.com/a-h/templ",
    docs = "https://templ.guide/quick-start/installation",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"development"},
    keywords = {"templ", "go", "html", "templates"},
    programs = {"templ"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/a-h/templ/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/a-h/templ/releases/download/${tag}/templ_Linux_x86_64.tar.gz",
                        aarch64 = "https://github.com/a-h/templ/releases/download/${tag}/templ_Linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/a-h/templ/releases/download/${tag}/templ_Darwin_x86_64.tar.gz",
                        aarch64 = "https://github.com/a-h/templ/releases/download/${tag}/templ_Darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/a-h/templ/releases/download/${tag}/templ_Windows_x86_64.tar.gz",
                        aarch64 = "https://github.com/a-h/templ/releases/download/${tag}/templ_Windows_arm64.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/a-h/templ/releases/download/v${version}/templ_Linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.3.1118" },
            ["0.3.1118"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "9dbe3b1d44c96eb4261c39c30b03efc2388c5c328b3fb3759ec3eebf96e5bc8a",
                    aarch64 = "a49ac8da8b158677a4908f9a13253bd35f6ede96a43cdef81a867cb12dc2b418",
                },
            },
        },
        macosx = {
            source = "https://github.com/a-h/templ/releases/download/v${version}/templ_Darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.3.1118" },
            ["0.3.1118"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "8fcb3ace667f17386acd4f054ac0dacfda345f04ccb9b24849337bdda3893803",
                    aarch64 = "4a29fbfd07b9c98361742444e18e4b26ae77f2520d9d243779dd975523daec1f",
                },
            },
        },
        windows = {
            source = "https://github.com/a-h/templ/releases/download/v${version}/templ_Windows_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.3.1118" },
            ["0.3.1118"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "07e66fdb9bcaf084e518cffcd2747a9ef122dca84f469402eef8d3fe714d6d39",
                    aarch64 = "447c85e4f75dc86083be631e606218989c873f7f167a9b0103f49f5c1d8c29a8",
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
import("xim.pkgindex.winpath")

local function required_files(exe)
    return { exe, "LICENSE", "README.md" }
end

function installed()
    return payload.present(required_files("templ"))
        or payload.present(required_files("templ.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file() or ""):gsub("\\", "/")
    local dir = pkginfo.install_dir()
    local windows = archive:find("templ_Windows_", 1, true) ~= nil
    if archive == "" or not os.isfile(archive) then
        error("templ: archive not found: " .. archive)
    end
    os.tryrm(dir)
    fs.mkdir_p(dir)
    -- Upstream tarballs are flat on every platform, with no enclosing directory.
    if windows then
        local sysroot = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
        -- exec-quoting-ok: cmd.exe must see the system tar executable unquoted.
        system.exec(string.format('%s\\System32\\tar.exe -xzf "%s" -C "%s"',
            sysroot, winpath.native(archive), winpath.native(dir)))
    else
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
    end
    payload.require(required_files(windows and "templ.exe" or "templ"))
    return true
end

function config()
    xvm.add("templ", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("templ")
    return true
end
