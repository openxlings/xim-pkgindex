-- Official archives contain rga, its required rga-preproc companion, license,
-- README and optional fzf integration scripts. Only the two core programs are
-- registered: fzf and heavyweight document/media adapters remain optional.
package = {
    spec = "2",
    name = "ripgrep-all",
    description = "Search text, archives, SQLite databases and documents with ripgrep",
    homepage = "https://github.com/phiresky/ripgrep-all",
    authors = {"phiresky"},
    licenses = {"AGPL-3.0-or-later"},
    repo = "https://github.com/phiresky/ripgrep-all",
    docs = "https://github.com/phiresky/ripgrep-all#readme",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "search", "tools"},
    keywords = {"rga", "ripgrep", "search", "archives", "rust"},
    programs = {"rga", "rga-preproc"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/phiresky/ripgrep-all/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/phiresky/ripgrep-all/releases/download/${tag}/ripgrep_all-${tag}-x86_64-unknown-linux-musl.tar.gz",
                            aarch64 = "https://github.com/phiresky/ripgrep-all/releases/download/${tag}/ripgrep_all-${tag}-aarch64-unknown-linux-gnu.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/phiresky/ripgrep-all/releases/download/${tag}/ripgrep_all-${tag}-x86_64-apple-darwin.tar.gz",
                            aarch64 = "https://github.com/phiresky/ripgrep-all/releases/download/${tag}/ripgrep_all-${tag}-aarch64-apple-darwin.tar.gz",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        source = {
            -- CN = the same bytes at gitcode.com/xlings-res/ripgrep-all
            GLOBAL = "https://github.com/phiresky/ripgrep-all/releases/download/v${version}/ripgrep_all-v${version}-${arch_alias}.tar.gz",
            CN = "https://gitcode.com/xlings-res/ripgrep-all/releases/download/${version}/ripgrep_all-v${version}-${arch_alias}.tar.gz",
        },
        linux = {
            -- Both GNU executables need libgcc_s, pthread, m, dl, libc and the
            -- aarch64 loader; their highest required GLIBC symbol is 2.18.
            -- Older clients without os.arch conservatively retain this closure.
            deps = {
                runtime = {"xim:ripgrep@>=14.0.0", "xim:glibc@>=2.39", "xim:gcc-runtime@>=15.1.0"},
            },
            ["latest"] = { ref = "0.10.10" },
            ["0.10.10"] = {
                arch_alias = {
                    x86_64 = "x86_64-unknown-linux-musl",
                    aarch64 = "aarch64-unknown-linux-gnu",
                },
                sha256 = {
                    x86_64 = "a969c25b182ac84aa672518313b5f741091decf7d93d03a020bcfe517b9ff4e8",
                    aarch64 = "2cd875ab6c78b27e4830b5bca92c570a8a8dcfb368bc71b189b65ac01fbc3020",
                },
                revision = 1,
            },
        },
        macosx = {
            deps = { runtime = {"xim:ripgrep@>=14.0.0"} },
            ["latest"] = { ref = "0.10.10" },
            ["0.10.10"] = {
                arch_alias = {
                    x86_64 = "x86_64-apple-darwin",
                    aarch64 = "aarch64-apple-darwin",
                },
                sha256 = {
                    x86_64 = "3d9fe75878ddab6a8e7abb66ab13af1bdea2844a02c479fb293b7bfb258ab353",
                    aarch64 = "9deeaa927779078568832b5b69ae57986ca917f24974bb4976c062f632846856",
                },
                revision = 1,
            },
        },
    },
}

-- The x86_64 musl executables are static PIEs. Keep their installation small
-- without dropping the GNU runtime dependencies needed by aarch64 clients.
local recipe_arch = (os.arch and os.arch())
if recipe_arch == "x86_64" then
    package.xpm.linux.deps.runtime = {"xim:ripgrep@>=14.0.0"}
end

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local required_files = {"rga", "rga-preproc", "LICENSE.md", "README.md"}

function installed()
    return payload.present(required_files)
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local stem = assert(archive:match("([^/]+)%.tar%.gz$"), "ripgrep-all: expected a tar.gz archive")
    payload.unpack{ extracted = stem, strip = 1 }
    payload.require(required_files)
    return true
end

function config()
    xvm.add("rga", { bindir = pkginfo.install_dir() })
    xvm.add("rga-preproc", { bindir = pkginfo.install_dir() })
    xvm.add("ripgrep-all", { type = "group" })
    return true
end

function uninstall()
    xvm.remove("rga")
    xvm.remove("rga-preproc")
    xvm.remove("ripgrep-all")
    return true
end
