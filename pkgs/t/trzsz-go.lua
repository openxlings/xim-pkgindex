-- Official trzsz/trzsz-go v1.2.0 archives, checked against
-- trzsz_1.2.0_checksums.txt. Updates are maintained manually.
-- Transfers require a trzsz-aware local terminal/client, or explicit wrapping
-- such as `trzsz ssh host`. No terminal configuration or shell aliases are set.
package = {
    spec = "2",
    name = "trzsz-go",
    description = "Terminal file transfers with trz/tsz and the trzsz command wrapper",
    homepage = "https://trzsz.github.io/go",
    repo = "https://github.com/trzsz/trzsz-go",
    docs = "https://trzsz.github.io/go",
    authors = {"trzsz contributors"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "network"},
    keywords = {"trzsz", "transfer", "terminal", "ssh"},
    programs = {"trz", "tsz", "trzsz"},
    xvm_enable = true,
    xpm = {
        linux = {
            source = "https://github.com/trzsz/trzsz-go/releases/download/v${version}/trzsz_${version}_linux_${arch}.tar.gz",
            ["latest"] = { ref = "1.2.0" },
            ["1.2.0"] = {
                sha256 = {
                    x86_64 = "70e3e0847177d4c7b681a8ec19fa00092e422a6c628ef9d8a5db6dfbf4612add",
                    aarch64 = "9a73c237b6b12af267e878591ff22a01c97ca9d1cd8125f9ff4ffd6df4fea97c",
                },
            },
        },
        macosx = {
            source = "https://github.com/trzsz/trzsz-go/releases/download/v${version}/trzsz_${version}_macos_${arch}.tar.gz",
            ["latest"] = { ref = "1.2.0" },
            ["1.2.0"] = {
                sha256 = {
                    x86_64 = "070a377c28926fe1f540bccad96f368bd93aa5ba678df17d1328726e7c62661d",
                    aarch64 = "b6f290e2b6f4d70783797d2fd96eabef9ec789eee402f05e7aa20253cb09b592",
                },
            },
        },
        windows = {
            source = "https://github.com/trzsz/trzsz-go/releases/download/v${version}/trzsz_${version}_windows_${arch}.zip",
            ["latest"] = { ref = "1.2.0" },
            ["1.2.0"] = {
                sha256 = {
                    x86_64 = "0b46318a0fc7e39beaf97e6f07ab257f5b36fdffc3304118b6f72412dbbb52ca",
                    aarch64 = "ed2d96019f7c3eeca63203b1e1725808a0a894dbbd3a26f8d9abec1d0852b1ec",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

function installed()
    return payload.present({"trz", "tsz", "trzsz"})
        or payload.present({"trz.exe", "tsz.exe", "trzsz.exe"})
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local stem = archive:match("([^/]+)$"):gsub("%.tar%.gz$", ""):gsub("%.zip$", "")
    payload.unpack({extracted = stem, strip = 1})
    local suffix = archive:match("%.zip$") and ".exe" or ""
    payload.require({"trz" .. suffix, "tsz" .. suffix, "trzsz" .. suffix})
    return true
end

function config()
    xvm.add("trzsz-go", {type = "group"})
    local binding = package.name .. "@" .. pkginfo.version()
    xvm.add("trz", {bindir = pkginfo.install_dir(), binding = binding})
    xvm.add("tsz", {bindir = pkginfo.install_dir(), binding = binding})
    xvm.add("trzsz", {bindir = pkginfo.install_dir(), binding = binding})
    return true
end

function uninstall()
    xvm.remove("trz")
    xvm.remove("tsz")
    xvm.remove("trzsz")
    xvm.remove("trzsz-go")
    return true
end
