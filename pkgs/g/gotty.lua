-- Official v1.11.0 archives contain only ./gotty; SHA256SUMS authenticates
-- all four targets. Linux ELFs are static; macOS uses only system libraries.
-- Upstream publishes no Windows binaries.
package = {
    spec = "2",
    name = "gotty",
    description = "Share a terminal command as a web application",
    homepage = "https://github.com/sorenisanerd/gotty",
    repo = "https://github.com/sorenisanerd/gotty",
    docs = "https://github.com/sorenisanerd/gotty#usage",
    authors = {"Iwasaki Yudai", "Søren L. Hansen"},
    maintainers = {"sorenisanerd"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "terminal"},
    keywords = {"gotty", "terminal", "pty", "websocket"},
    programs = {"gotty"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/sorenisanerd/gotty/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/sorenisanerd/gotty/releases/download/${tag}/gotty_${tag}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/sorenisanerd/gotty/releases/download/${tag}/gotty_${tag}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/sorenisanerd/gotty/releases/download/${tag}/gotty_${tag}_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/sorenisanerd/gotty/releases/download/${tag}/gotty_${tag}_darwin_arm64.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/sorenisanerd/gotty/releases/download/v${version}/gotty_v${version}_linux_${arch_alias}.tar.gz",
            latest = { ref = "1.11.0" },
            ["1.11.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "08411d7389f9739861acc283541b9671a9d286e0aaa18f9ca946dc3cd9333be1",
                    aarch64 = "f3066e9f6b3614fa9431aa0e0c1836c42cc445c377ba82d0c9623d0061e2e747",
                },
            },
        },
        macosx = {
            source = "https://github.com/sorenisanerd/gotty/releases/download/v${version}/gotty_v${version}_darwin_${arch_alias}.tar.gz",
            latest = { ref = "1.11.0" },
            ["1.11.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "7e6edb8d1a531d9bea47e41ad52d756c52e37e3c52082816c07ffa738f6476a0",
                    aarch64 = "7fbd0f853488990fa6d2b4dbfb0825e23bb4f28092893610ce96f4b1cb4a37f1",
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

local FILES = { "gotty" }

function installed()
    assert(type(payload.present) == "function", "gotty requires the index payload module")
    return payload.present(FILES) and pkginfo.version() or false
end

function install()
    assert(type(payload.require) == "function", "gotty requires the index payload module")
    -- Flat POSIX archives are extracted beside the download by the client;
    -- payload.unpack handles rooted directories and Windows zips, not this case.
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local parent = archive:match("^(.*)/[^/]+$") or "."
    local source = parent .. "/gotty"
    assert(os.isfile(source), "gotty: missing extracted file " .. source)
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(source, dir .. "/gotty")
    shell.exec({ "chmod", "+x", dir .. "/gotty" })
    return payload.require(FILES)
end

function config()
    xvm.add("gotty", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("gotty")
    return true
end
