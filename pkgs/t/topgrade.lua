package = {
    spec = "2",
    name = "topgrade",
    description = "Upgrade installed software using the package managers already available on your system",
    homepage = "https://github.com/topgrade-rs/topgrade",
    repo = "https://github.com/topgrade-rs/topgrade",
    docs = "https://github.com/topgrade-rs/topgrade#readme",
    licenses = {"GPL-3.0"},
    maintainers = {"topgrade-rs"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "tools"},
    keywords = {"topgrade", "upgrade", "update", "rust"},
    programs = {"topgrade"},
    xvm_enable = true,

    xpm = {
        linux = {
            source = "https://github.com/topgrade-rs/topgrade/releases/download/v${version}/topgrade-v${version}-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "17.17.0" },
            ["17.17.0"] = {
                sha256 = {
                    x86_64 = "41c3e9e79ae7274461bad910401545250ffca1240805a55266270ef0af85c313",
                    aarch64 = "10cccced7dd5bf1f27cbc7b8b333ea5f7bbbf818290b0a2452aa947f4dd01c08",
                },
            },
        },
        macosx = {
            source = "https://github.com/topgrade-rs/topgrade/releases/download/v${version}/topgrade-v${version}-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "17.17.0" },
            ["17.17.0"] = {
                sha256 = {
                    x86_64 = "16dca6ceb97021f26ea021faa98e00133d97f9cd42b30fa9e54a33d7021685a0",
                    aarch64 = "8954d5ab7f559420be7cf4c6b4f10145abdb84e16d47d0379d42aa9c89de592b",
                },
            },
        },
        -- Upstream does not publish a Windows aarch64 archive.
        windows = {
            source = "https://github.com/topgrade-rs/topgrade/releases/download/v${version}/topgrade-v${version}-${arch}-pc-windows-msvc.zip",
            ["latest"] = { ref = "17.17.0" },
            ["17.17.0"] = {
                sha256 = {
                    x86_64 = "a411c6267f7bab1d012051594c2bc169a0ba797dcb6236caebdead3e520e030c",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

-- Every upstream archive is flat and contains only the executable. Installing
-- this package never runs topgrade or any of the host's package managers.
function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local exe = archive:match("%.zip$") and "topgrade.exe" or "topgrade"
    if archive:match("%.zip$") then
        payload.unpack{}
    else
        local parent = archive:match("^(.*)/[^/]+$") or "."
        os.tryrm(pkginfo.install_dir())
        os.mkdir(pkginfo.install_dir())
        os.mv(parent .. "/topgrade", pkginfo.install_dir() .. "/topgrade")
    end
    return payload.require{exe}
end

function config()
    xvm.add("topgrade", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("topgrade")
    return true
end
