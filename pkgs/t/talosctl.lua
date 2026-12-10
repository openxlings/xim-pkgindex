-- Official standalone talosctl clients; no Talos OS images or CNI bundle.
-- SHA256 values are published in the v1.14.7 release's sha256sum.txt.
package = {
    spec = "2",
    name = "talosctl",
    description = "Command-line client for Talos Linux",
    homepage = "https://www.talos.dev",
    authors = {"Sidero Labs"},
    licenses = {"MPL-2.0"},
    repo = "https://github.com/siderolabs/talos",
    docs = "https://www.talos.dev/latest/reference/cli/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "cli", "kubernetes"},
    keywords = {"talosctl", "talos", "kubernetes"},
    programs = {"talosctl"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/siderolabs/talos/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/siderolabs/talos/releases/download/${tag}/talosctl-linux-amd64",
                        aarch64 = "https://github.com/siderolabs/talos/releases/download/${tag}/talosctl-linux-arm64",
                    },
                    macosx = {
                        x86_64 = "https://github.com/siderolabs/talos/releases/download/${tag}/talosctl-darwin-amd64",
                        aarch64 = "https://github.com/siderolabs/talos/releases/download/${tag}/talosctl-darwin-arm64",
                    },
                    windows = {
                        x86_64 = "https://github.com/siderolabs/talos/releases/download/${tag}/talosctl-windows-amd64.exe",
                        aarch64 = "https://github.com/siderolabs/talos/releases/download/${tag}/talosctl-windows-arm64.exe",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/talosctl
                GLOBAL = "https://github.com/siderolabs/talos/releases/download/v${version}/talosctl-linux-${arch_alias}",
                CN = "https://gitcode.com/xlings-res/talosctl/releases/download/${version}/talosctl-linux-${arch_alias}",
            },
            ["latest"] = { ref = "1.14.7" },
            ["1.14.7"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "823deb86e20d79f08d000b266e63e4bffc772ee80364ce405bad5659bcacfb18",
                    aarch64 = "b5537c9e59ab60c763bee9ab476bf936ecd400799ff670e1f1e8e19182f8233a",
                },
                revision = 1,
            },
        },
        macosx = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/talosctl
                GLOBAL = "https://github.com/siderolabs/talos/releases/download/v${version}/talosctl-darwin-${arch_alias}",
                CN = "https://gitcode.com/xlings-res/talosctl/releases/download/${version}/talosctl-darwin-${arch_alias}",
            },
            ["latest"] = { ref = "1.14.7" },
            ["1.14.7"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "a3e375d001ea04e9b4161eb9976ab14abd4e77957e9b6d33e894a41a7c6152eb",
                    aarch64 = "7eb6696ead7f6b1a2451fc50f022f4634cdaf7298af963e13c290c5583e185b9",
                },
                revision = 1,
            },
        },
        windows = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/talosctl
                GLOBAL = "https://github.com/siderolabs/talos/releases/download/v${version}/talosctl-windows-${arch_alias}.exe",
                CN = "https://gitcode.com/xlings-res/talosctl/releases/download/${version}/talosctl-windows-${arch_alias}.exe",
            },
            ["latest"] = { ref = "1.14.7" },
            ["1.14.7"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "7dcc418ffbd8a42a340a469c092ada4df38a0c980ec89e41fbc2009da3634743",
                    aarch64 = "2ee3d3bb8c91237f818dd178ef51a378ab80f4c0b75fb8d67c5f2233706af6ae",
                },
                revision = 1,
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    if tostring(pkginfo.install_file()):lower():match("%.exe$") then
        return {"talosctl.exe"}
    end
    return {"talosctl"}
end

function installed()
    return payload.present(required_files())
end

function install()
    local files = required_files()
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(pkginfo.install_file(), dir .. "/" .. files[1])
    if files[1] ~= "talosctl.exe" then
        system.exec(string.format('chmod +x "%s/talosctl"', dir))
    end
    return payload.require(files)
end

function config()
    xvm.add("talosctl", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("talosctl")
    return true
end
