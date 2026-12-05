-- dumb-init - Minimal init system for containers.
--
-- v1.2.5 was verified against Yelp/dumb-init's official v1.2.5 release:
--   * linux x86_64: dumb-init_1.2.5_x86_64 (SHA256 e874b55f...)
--   * linux aarch64: dumb-init_1.2.5_aarch64 (SHA256 b7d648f9...)
-- The complete digests are recorded below from the upstream sha256sums asset.
-- These are raw executable files (not Debian packages). The upstream Makefile
-- uses CFLAGS=-static, so both release binaries are statically linked and do
-- not require a host libc or any runtime package.
package = {
    spec = "2",
    name = "dumb-init",
    description = "A minimal init system for Linux containers",
    homepage = "https://github.com/Yelp/dumb-init",
    authors = {"Yelp"},
    licenses = {"MIT"},
    repo = "https://github.com/Yelp/dumb-init",
    docs = "https://github.com/Yelp/dumb-init#readme",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"containers", "system", "tools"},
    keywords = {"init", "container", "process", "signal"},
    programs = {"dumb-init"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/Yelp/dumb-init/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/Yelp/dumb-init/releases/download/${tag}/dumb-init_${version}_x86_64",
                            aarch64 = "https://github.com/Yelp/dumb-init/releases/download/${tag}/dumb-init_${version}_aarch64",
                        },
                    },
                    required = true,
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/Yelp/dumb-init/releases/download/v${version}/dumb-init_${version}_${arch}",
            ["latest"] = { ref = "1.2.5" },
            ["1.2.5"] = {
                sha256 = {
                    x86_64 = "e874b55f3279ca41415d290c512a7ba9d08f98041b28ae7c2acb19a545f1c4df",
                    aarch64 = "b7d648f97154a99c539b63c55979cd29f005f88430fb383007fe3458340b795e",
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

function installed()
    return payload.present({ "dumb-init" })
end

function install()
    local src = pkginfo.install_file()
    local dir = pkginfo.install_dir()
    local exe = "dumb-init"
    if not src or not os.isfile(src) then
        error("dumb-init: downloaded executable is missing: " .. tostring(src))
    end

    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(src, dir .. "/" .. exe)
    system.exec(string.format([[chmod +x "%s"]], dir .. "/" .. exe))
    return payload.require({ exe })
end

function config()
    xvm.add("dumb-init", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("dumb-init")
    return true
end
