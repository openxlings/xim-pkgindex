-- Official v0.35.0 archives: Linux contains
-- target/x86_64-unknown-linux-musl/release/fclones; Windows contains fclones.exe.
-- The Linux executable is static PIE (no DT_NEEDED); Windows imports only OS DLLs.
-- Upstream publishes neither macOS nor aarch64 binaries for this release.
package = {
    spec = "2",
    name = "fclones",
    description = "Efficient duplicate file finder with parallel scanning and hashing",
    homepage = "https://github.com/pkolaczk/fclones",
    authors = {"Piotr Kolaczkowski"},
    licenses = {"MIT"},
    repo = "https://github.com/pkolaczk/fclones",
    docs = "https://github.com/pkolaczk/fclones#readme",

    type = "package",
    archs = {"x86_64"},
    status = "stable",
    categories = {"cli", "tools", "filesystem"},
    keywords = {"duplicates", "files", "disk", "hashing", "deduplication"},
    programs = {"fclones"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/pkolaczk/fclones/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/pkolaczk/fclones/releases/download/${tag}/fclones-${version}-linux-musl-x86_64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/pkolaczk/fclones/releases/download/${tag}/fclones-${version}-windows-x86_64.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/pkolaczk/fclones/releases/download/v${version}/fclones-${version}-linux-musl-${arch}.tar.gz",
            ["latest"] = { ref = "0.35.0" },
            ["0.35.0"] = {
                sha256 = {
                    x86_64 = "9eae0466e5b78871cf25822e503ee9efbfa28dc36cc167060c4a4920306389ac",
                },
            },
        },
        windows = {
            source = "https://github.com/pkolaczk/fclones/releases/download/v${version}/fclones-${version}-windows-${arch}.zip",
            ["latest"] = { ref = "0.35.0" },
            ["0.35.0"] = {
                sha256 = {
                    x86_64 = "cbbc14167d93d3c550af5e38b617437b9c89b8eb3a5aaf8903a9ea6e5b551424",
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

local function executable()
    return os.getenv("OS") == "Windows_NT" and "fclones.exe" or "fclones"
end

function installed()
    return payload.present({ executable() })
end

function install()
    local archive = pkginfo.install_file()
    local dir = pkginfo.install_dir()
    if executable() == "fclones.exe" then
        payload.unpack{}
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({ "tar", "-xzf", archive, "--strip-components=3", "-C", dir })
        shell.exec({ "chmod", "+x", dir .. "/fclones" })
    end
    return payload.require({ executable() })
end

function config()
    xvm.add("fclones", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("fclones")
    return true
end
