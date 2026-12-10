-- Official 7.0.0 archives contain only tspin (tspin.exe on Windows).
-- SHA256 values match both the GitHub release asset digests and downloaded bytes.
package = {
    spec = "2",
    name = "tailspin",
    description = "A log file highlighter with automatic pattern recognition",
    homepage = "https://github.com/bensadeh/tailspin",
    repo = "https://github.com/bensadeh/tailspin",
    docs = "https://github.com/bensadeh/tailspin#usage",
    authors = {"Ben Sadeh"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "tools"},
    keywords = {"tailspin", "tspin", "logs", "syntax-highlighting", "rust"},
    programs = {"tspin"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/bensadeh/tailspin/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/bensadeh/tailspin/releases/download/${tag}/tailspin-x86_64-unknown-linux-musl.tar.gz",
                        aarch64 = "https://github.com/bensadeh/tailspin/releases/download/${tag}/tailspin-aarch64-unknown-linux-musl.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/bensadeh/tailspin/releases/download/${tag}/tailspin-x86_64-apple-darwin.tar.gz",
                        aarch64 = "https://github.com/bensadeh/tailspin/releases/download/${tag}/tailspin-aarch64-apple-darwin.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/bensadeh/tailspin/releases/download/${tag}/tailspin-x86_64-pc-windows-msvc.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/bensadeh/tailspin/releases/download/${version}/tailspin-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "7.0.0" },
            ["7.0.0"] = {
                sha256 = {
                    x86_64 = "f2de9268dc24811908e63a170507d860ac90c7f6a2f1937f59e5cca78cef21a2",
                    aarch64 = "de78d9e9204af6817cc3dae342e92d41c41975c2bb11ae1abeabf30c43bc86ad",
                },
            },
        },
        macosx = {
            source = "https://github.com/bensadeh/tailspin/releases/download/${version}/tailspin-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "7.0.0" },
            ["7.0.0"] = {
                sha256 = {
                    x86_64 = "27e38a1e132234a208cf228b0671b27d59a0484b54d4b4fe356d2cd4ed78f41e",
                    aarch64 = "8a815e7c2449c8ba3d25a475cdd92d9d9127b991d7b46e73623d2992e4bb9ce4",
                },
            },
        },
        windows = {
            source = "https://github.com/bensadeh/tailspin/releases/download/${version}/tailspin-${arch}-pc-windows-msvc.zip",
            ["latest"] = { ref = "7.0.0" },
            ["7.0.0"] = {
                sha256 = {
                    x86_64 = "69f6301c93288a17806a7ddbf46bb0f33f400bc4059bf12bb7b94d38b2aa9bd9",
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
    return payload.present({"tspin"}) or payload.present({"tspin.exe"})
end

function install()
    local archive = tostring(pkginfo.install_file())
    local is_windows = archive:match("%.zip$") ~= nil
    if is_windows then
        payload.unpack{}
    else
        -- Flat tarballs have no wrapper directory for payload.unpack to move.
        local dir = pkginfo.install_dir()
        os.tryrm(dir)
        fs.mkdir_p(dir)
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
    end
    payload.require({is_windows and "tspin.exe" or "tspin"})
    return true
end

function config()
    xvm.add("tspin", {bindir = pkginfo.install_dir()})
    return true
end

function uninstall()
    xvm.remove("tspin")
    return true
end
