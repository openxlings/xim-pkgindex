-- Official v5.3.0 archives are flat and contain ticker[.exe], LICENSE and README.md.
-- Linux binaries are statically linked; macOS provides native Intel/Apple Silicon builds.
package = {
    spec = "2",
    name = "ticker",
    description = "Terminal stock ticker and portfolio gain/loss tracker",
    homepage = "https://github.com/achannarasappa/ticker",
    repo = "https://github.com/achannarasappa/ticker",
    docs = "https://github.com/achannarasappa/ticker#readme",
    maintainers = {"achannarasappa"},
    licenses = {"GPL-3.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "tools"},
    keywords = {"ticker", "finance", "stocks", "portfolio", "tui"},
    programs = {"ticker"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/achannarasappa/ticker/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/achannarasappa/ticker/releases/download/${tag}/ticker-${version}-linux-amd64.tar.gz",
                            aarch64 = "https://github.com/achannarasappa/ticker/releases/download/${tag}/ticker-${version}-linux-arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/achannarasappa/ticker/releases/download/${tag}/ticker-${version}-mac-amd64.tar.gz",
                            aarch64 = "https://github.com/achannarasappa/ticker/releases/download/${tag}/ticker-${version}-mac-arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/achannarasappa/ticker/releases/download/${tag}/ticker-${version}-windows-amd64.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/achannarasappa/ticker/releases/download/v${version}/ticker-${version}-linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "5.3.0" },
            ["5.3.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "fa4991f1c963559d0a27dec6ddc35cff411954a6f62ae3c2c3dc24d9ffedc12a",
                    aarch64 = "98f1316362cd48a2a235bb2088fc8b7514e58aaeb6b3a3992e0b70facfde94ca",
                },
            },
        },
        macosx = {
            source = "https://github.com/achannarasappa/ticker/releases/download/v${version}/ticker-${version}-mac-${arch_alias}.tar.gz",
            ["latest"] = { ref = "5.3.0" },
            ["5.3.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "bc764ccb3681fcdb996bf342c7344696774621a1873be6ed5c31275d61de3695",
                    aarch64 = "44204575e0f49387572dc50c61c365f22f9e6fc33a24e5200381c54decded71a",
                },
            },
        },
        windows = {
            source = "https://github.com/achannarasappa/ticker/releases/download/v${version}/ticker-${version}-windows-amd64.zip",
            ["latest"] = { ref = "5.3.0" },
            ["5.3.0"] = {
                sha256 = {
                    x86_64 = "c661900c72a2d8a0c1cbba218afef7e047aa8b829d31f5c0bb1667a86436cc76",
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

function installed()
    return payload.present({ "ticker", "LICENSE", "README.md" })
        or payload.present({ "ticker.exe", "LICENSE", "README.md" })
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    local windows = archive:lower():match("%.zip$") ~= nil
    local exe = windows and "ticker.exe" or "ticker"
    if windows then
        payload.unpack{}
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({ "tar", "-xzf", archive, "-C", dir })
        shell.exec({ "chmod", "+x", dir .. "/" .. exe })
    end
    payload.require({ exe, "LICENSE", "README.md" })
    return true
end

function config()
    xvm.add("ticker", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("ticker")
    return true
end
