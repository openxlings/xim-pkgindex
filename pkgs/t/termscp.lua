-- Upstream Unix archives are flat and contain only termscp.
-- macOS aarch64 links to unbundled Homebrew dylibs; Windows needs an unbundled
-- VC++ runtime with no verified xpkg dependency. Neither target is advertised.
package = {
    spec = "2",
    name = "termscp",
    description = "Terminal file transfer and explorer supporting SCP, SFTP, FTP, S3, GCS, SMB and WebDAV",
    homepage = "https://termscp.rs",
    repo = "https://github.com/veeso/termscp",
    docs = "https://docs.termscp.rs",
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "tools"},
    keywords = {"termscp", "file-transfer", "scp", "sftp", "ftp", "tui"},
    programs = {"termscp"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/veeso/termscp/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/veeso/termscp/releases/download/${tag}/termscp-v${version}-x86_64-unknown-linux-musl.tar.gz",
                        aarch64 = "https://github.com/veeso/termscp/releases/download/${tag}/termscp-v${version}-aarch64-unknown-linux-musl.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/veeso/termscp/releases/download/${tag}/termscp-v${version}-x86_64-apple-darwin.tar.gz",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/veeso/termscp/releases/download/v${version}/termscp-v${version}-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "1.2.3" },
            ["1.2.3"] = {
                sha256 = {
                    x86_64 = "aa8c2c4d2027d35df61ec48dccb7f786475c798890226c2e62700769c8d6586c",
                    aarch64 = "7863bf6213c3e3f38b379012c98179a220c94a929dfcae684885b21788905f1c",
                },
            },
        },
        macosx = {
            source = "https://github.com/veeso/termscp/releases/download/v${version}/termscp-v${version}-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "1.2.3" },
            ["1.2.3"] = {
                sha256 = {
                    x86_64 = "51b2681c0dbba0735cd4f409fbed5a9f419803652aa2957cf169c18449b2bde0",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

function installed()
    return payload.present{"termscp"}
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local parent = archive:match("^(.*)/[^/]+$") or "."
    os.tryrm(pkginfo.install_dir())
    os.mkdir(pkginfo.install_dir())
    os.mv(parent .. "/termscp", pkginfo.install_dir() .. "/termscp")
    return payload.require{"termscp"}
end

function config()
    xvm.add("termscp", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("termscp")
    return true
end
