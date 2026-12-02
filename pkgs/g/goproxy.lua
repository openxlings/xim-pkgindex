-- Only upstream's free GPL edition: never use the _commercial assets.
-- Linux ARM64 uses upstream's arm64-v8 build; Windows has no ARM64 asset.
package = {
    spec = "2",
    name = "goproxy",
    description = "Free HTTP, SOCKS, TCP and UDP proxy command-line toolkit",
    homepage = "https://github.com/snail007/goproxy",
    repo = "https://github.com/snail007/goproxy",
    docs = "https://github.com/snail007/goproxy#readme",
    maintainers = {"snail007"},
    licenses = {"GPL-3.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "cli"},
    keywords = {"proxy", "http", "socks", "tcp", "udp"},
    programs = {"proxy", "goproxy"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/snail007/goproxy/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/snail007/goproxy/releases/download/${tag}/proxy-linux-amd64.tar.gz",
                            aarch64 = "https://github.com/snail007/goproxy/releases/download/${tag}/proxy-linux-arm64-v8.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/snail007/goproxy/releases/download/${tag}/proxy-darwin-amd64.tar.gz",
                            aarch64 = "https://github.com/snail007/goproxy/releases/download/${tag}/proxy-darwin-arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/snail007/goproxy/releases/download/${tag}/proxy-windows-amd64.tar.gz",
                        },
                    },
                },
            },
        },
    },
    -- Official release-asset SHA256 digests, verified against all five downloads.
    xpm = {
        linux = {
            source = "https://github.com/snail007/goproxy/releases/download/v${version}/proxy-linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "15.3" },
            ["15.3"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64-v8" },
                sha256 = {
                    x86_64 = "00be86a17b16c4444fe86766e715c86a95d9e8e7bdf1b0b902ecd8bcf9cd8a54",
                    aarch64 = "dd230006c13caee98d66233a2b5764ad8d3d58e6ea081cec61344ada8f55d015",
                },
            },
        },
        macosx = {
            source = "https://github.com/snail007/goproxy/releases/download/v${version}/proxy-darwin-${arch_alias}.tar.gz",
            ["latest"] = { ref = "15.3" },
            ["15.3"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "6c16a43752ad61dd3c7740f7a4a8a9113fbd3f661e44be4c17e744287a564d0e",
                    aarch64 = "6f57ebf0c37dcbe950292b0afaa1903e2542e07096a75aebe748ea2c88f843bf",
                },
            },
        },
        windows = {
            source = "https://github.com/snail007/goproxy/releases/download/v${version}/proxy-windows-${arch_alias}.tar.gz",
            ["latest"] = { ref = "15.3" },
            ["15.3"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "c3e064c6396d4e63f0d48fcd63fd44bd604b3a70aa22853ed7c21e3d48c1ca3f",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.fs")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files(exe)
    return { exe, "direct", "blocked", "hosts", "resolve.rules", "rewriter.rules",
        "stop", "only", "ip.allow", "ip.deny", "ip.limit", "auth-file", "rhttp.toml" }
end

function installed()
    return payload.present(required_files("proxy"))
        or payload.present(required_files("proxy.exe"))
end
function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local parent = archive:match("^(.*)/[^/]+$") or "."
    local windows = archive:find("proxy-windows-", 1, true) ~= nil
    local executable = windows and "proxy.exe" or "proxy"
    local files = required_files(executable)
    os.tryrm(pkginfo.install_dir())
    fs.mkdir_p(pkginfo.install_dir())
    for _, name in ipairs(files) do
        os.mv(parent .. "/" .. name, pkginfo.install_dir() .. "/" .. name)
    end
    return payload.require(files)
end

function config()
    local bindir = pkginfo.install_dir()
    xvm.add("proxy", { bindir = bindir })
    xvm.add("goproxy", { bindir = bindir, alias = "proxy" })
    return true
end
function uninstall()
    xvm.remove("proxy")
    xvm.remove("goproxy")
    return true
end
