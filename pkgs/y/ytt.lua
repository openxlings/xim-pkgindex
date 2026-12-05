-- Upstream v0.56.0 raw binaries, verified against release checksums.txt.
-- Linux binaries are statically linked; no host runtime dependency is needed.
package = {
    spec = "2",
    name = "ytt",
    description = "YAML-aware configuration templating with overlays and data values",
    homepage = "https://carvel.dev/ytt/",
    repo = "https://github.com/carvel-dev/ytt",
    docs = "https://carvel.dev/ytt/docs/",
    licenses = {"Apache-2.0"},
    maintainers = {"carvel-dev"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "configuration"},
    keywords = {"yaml", "templating", "carvel", "starlark"},
    programs = {"ytt"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/carvel-dev/ytt/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/carvel-dev/ytt/releases/download/${tag}/ytt-linux-amd64",
                        aarch64 = "https://github.com/carvel-dev/ytt/releases/download/${tag}/ytt-linux-arm64",
                    },
                    macosx = {
                        x86_64 = "https://github.com/carvel-dev/ytt/releases/download/${tag}/ytt-darwin-amd64",
                        aarch64 = "https://github.com/carvel-dev/ytt/releases/download/${tag}/ytt-darwin-arm64",
                    },
                    windows = {
                        x86_64 = "https://github.com/carvel-dev/ytt/releases/download/${tag}/ytt-windows-amd64.exe",
                        aarch64 = "https://github.com/carvel-dev/ytt/releases/download/${tag}/ytt-windows-arm64.exe",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/carvel-dev/ytt/releases/download/v${version}/ytt-linux-${arch_alias}",
            ["latest"] = { ref = "0.56.0" },
            ["0.56.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "b6dd3ed8774c98e17f0e6d5d50486ab796b455d4068cc2dde761e78694303300",
                    aarch64 = "291f93782a09e18157ba43e17476c2644477fae0e81277452a25ff545f47fbb1",
                },
            },
        },
        macosx = {
            source = "https://github.com/carvel-dev/ytt/releases/download/v${version}/ytt-darwin-${arch_alias}",
            ["latest"] = { ref = "0.56.0" },
            ["0.56.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "3beab0170d8bb5ec9734a5e2d9ebce3e14f6ec61556a2a29bef867ced66b61dd",
                    aarch64 = "8ef36098e7543e229de84edd773870ac24f0f73ac1d24aa372a165f53a63e59d",
                },
            },
        },
        windows = {
            source = "https://github.com/carvel-dev/ytt/releases/download/v${version}/ytt-windows-${arch_alias}.exe",
            ["latest"] = { ref = "0.56.0" },
            ["0.56.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "0f19a319ade9c6983f1cf8f0423caf0ec87c50b5a4a9bf7a91206779bcf169b6",
                    aarch64 = "03e0d7dd1f9005480678906fb76ad16719bc61e47e119a48560886375fa72e89",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

local function executable()
    return pkginfo.install_file():lower():match("%.exe$") and "ytt.exe" or "ytt"
end

function installed()
    return payload.present{ executable() }
end

function install()
    local name = executable()
    local target = pkginfo.install_dir() .. "/" .. name
    os.mkdir(pkginfo.install_dir())
    os.cp(pkginfo.install_file(), target)
    if name == "ytt" then
        shell.exec({"chmod", "+x", target})
    end
    return payload.require{ name }
end

function config()
    xvm.add("ytt")
    return true
end

function uninstall()
    xvm.remove("ytt")
    return true
end
