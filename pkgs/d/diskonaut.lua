-- Upstream 0.11.0 publishes one Linux x86-64 musl archive only.
-- Its sole entry is executable `diskonaut` at the archive root (static ELF;
-- no dynamic section). SHA256 was computed from the official release download;
-- upstream publishes neither checksum sidecars nor GitHub asset digests.
-- macOS, Windows, and aarch64 require source builds and are not declared here.
package = {
    spec = "2",
    name = "diskonaut",
    description = "Terminal disk space navigator with an interactive treemap",
    homepage = "https://github.com/imsnif/diskonaut",
    authors = {"Aram Drevekenin"},
    maintainers = {"https://github.com/imsnif/diskonaut/graphs/contributors"},
    licenses = {"MIT"},
    repo = "https://github.com/imsnif/diskonaut",
    docs = "https://github.com/imsnif/diskonaut#readme",
    type = "package",
    archs = {"x86_64"},
    status = "stable",
    categories = {"tools", "filesystem"},
    keywords = {"diskonaut", "disk-usage", "treemap", "terminal"},
    programs = {"diskonaut"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/imsnif/diskonaut/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/imsnif/diskonaut/releases/download/${tag}/diskonaut-${version}-unknown-linux-musl.tar.gz",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        source = "https://github.com/imsnif/diskonaut/releases/download/${version}/diskonaut-${version}-unknown-linux-musl.tar.gz",
        linux = {
            ["latest"] = { ref = "0.11.0" },
            ["0.11.0"] = {
                sha256 = {
                    x86_64 = "ec4f0103b5e507e15752bb1958644bc168d6ad277c59dd12a771fb28178bf725",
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
    return payload.present({"diskonaut"})
end

function install()
    local archive = pkginfo.install_file()
    if not os.isfile(archive) then
        error("diskonaut: archive not found at " .. tostring(archive))
    end
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    -- Extract into the package root, not the shared flat-archive staging area.
    system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
    payload.require({"diskonaut"})
    return true
end

function config()
    xvm.add("diskonaut", {bindir = pkginfo.install_dir()})
    return true
end

function uninstall()
    xvm.remove("diskonaut")
    return true
end
