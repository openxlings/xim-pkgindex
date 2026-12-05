-- Official raw binaries, checked against v0.7.7/sha256sums.txt.
-- Linux builds are static; macOS and Windows publish x86_64 only.
-- Docker/container access is needed only for the interactive UI, not install,
-- version (-v), or help (-h). No daemon or host configuration is installed.
package = {
    spec = "2",
    name = "ctop",
    description = "Top-like interface for container metrics",
    homepage = "https://github.com/bcicen/ctop",
    authors = {"VektorLab"},
    licenses = {"MIT"},
    repo = "https://github.com/bcicen/ctop",
    docs = "https://github.com/bcicen/ctop#readme",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "containers", "monitoring", "tools"},
    keywords = {"ctop", "docker", "container", "metrics", "top"},
    programs = {"ctop"},
    xvm_enable = true,

    -- Only the upstream assets are verified; no CN mirror is assumed.
    extensions = {
        autoupdate = {
            source = "https://github.com/bcicen/ctop/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/bcicen/ctop/releases/download/${tag}/ctop-${version}-linux-amd64",
                            aarch64 = "https://github.com/bcicen/ctop/releases/download/${tag}/ctop-${version}-linux-arm64",
                        },
                        macosx = {
                            x86_64 = "https://github.com/bcicen/ctop/releases/download/${tag}/ctop-${version}-darwin-amd64",
                        },
                        windows = {
                            x86_64 = "https://github.com/bcicen/ctop/releases/download/${tag}/ctop-${version}-windows-amd64",
                        },
                    },
                    required = true,
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/bcicen/ctop/releases/download/v${version}/ctop-${version}-linux-${arch_alias}",
            ["latest"] = { ref = "0.7.7" },
            ["0.7.7"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "b78374734ebe3d14b6edee3d5512c911c250d7fa7f3f964cb00acd3bc5a02a09",
                    aarch64 = "d8d91e0fea53a8c78fa81192f078272e5a92f0ea6c4f0e38ec7c944d76e6f02f",
                },
            },
        },
        macosx = {
            source = "https://github.com/bcicen/ctop/releases/download/v${version}/ctop-${version}-darwin-${arch_alias}",
            ["latest"] = { ref = "0.7.7" },
            ["0.7.7"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "1f83852ec37fbe3ba12364c64fd070ac3b7ea233c61e81cd076d54f0a2c932bf",
                },
            },
        },
        windows = {
            source = "https://github.com/bcicen/ctop/releases/download/v${version}/ctop-${version}-windows-${arch_alias}",
            ["latest"] = { ref = "0.7.7" },
            ["0.7.7"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "77a980cbd716e63fc6b3ca9ec8c78d5e602c3d02e88d4a7613033dd4caeda5a7",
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
    return payload.present({"ctop"}) or payload.present({"ctop.exe"})
end

function install()
    local src = tostring(pkginfo.install_file() or "")
    assert(os.isfile(src), "ctop: missing downloaded binary: " .. src)
    -- The Windows upstream asset intentionally has no .exe extension.
    local basename = src:gsub("\\", "/"):match("([^/]+)$") or ""
    local windows = basename:find("-windows-", 1, true) ~= nil
    local executable = windows and "ctop.exe" or "ctop"
    local dir = pkginfo.install_dir()
    local target = dir .. "/" .. executable
    fs.mkdir_p(dir)
    os.mv(src, target)
    if not windows then
        system.exec(string.format('chmod +x "%s"', target))
    end
    payload.require({executable})
    return true
end

function config()
    xvm.add("ctop", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("ctop")
    return true
end
