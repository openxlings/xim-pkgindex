-- Official v2.5.0 raw binaries; all six SHA256 values match GitHub asset digests.
-- Linux payloads are statically linked and need no host runtime package.
package = {
    spec = "2",
    name = "jd",
    description = "Structural JSON and YAML diff and patch utility",
    homepage = "https://github.com/josephburnett/jd",
    repo = "https://github.com/josephburnett/jd",
    docs = "https://github.com/josephburnett/jd#command-line-usage",
    licenses = {"MIT"},
    maintainers = {"josephburnett"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools"},
    keywords = {"json", "yaml", "diff", "patch"},
    programs = {"jd"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/josephburnett/jd/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/josephburnett/jd/releases/download/${tag}/jd-amd64-linux",
                        aarch64 = "https://github.com/josephburnett/jd/releases/download/${tag}/jd-arm64-linux",
                    },
                    macosx = {
                        x86_64 = "https://github.com/josephburnett/jd/releases/download/${tag}/jd-amd64-darwin",
                        aarch64 = "https://github.com/josephburnett/jd/releases/download/${tag}/jd-arm64-darwin",
                    },
                    windows = {
                        x86_64 = "https://github.com/josephburnett/jd/releases/download/${tag}/jd-amd64-windows.exe",
                        aarch64 = "https://github.com/josephburnett/jd/releases/download/${tag}/jd-arm64-windows.exe",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/josephburnett/jd/releases/download/v${version}/jd-${arch_alias}-linux",
            ["latest"] = { ref = "2.5.0" },
            ["2.5.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "785dbbb8af613269539de952f7444f66f7cfbeb886c037495c4f0b2c3680db27",
                    aarch64 = "3c45a7b95a0fa7e0fd0dbeb65e02a40ba46078d9b27129b3455b8f7f650d3a80",
                },
            },
        },
        macosx = {
            source = "https://github.com/josephburnett/jd/releases/download/v${version}/jd-${arch_alias}-darwin",
            ["latest"] = { ref = "2.5.0" },
            ["2.5.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "8d9842a654c90842fca6f14fff18c29c9b28ca04867afce0f18ee390fa467c7e",
                    aarch64 = "ff8d095f9b5cacfac2cf54c30b227b6535dabd1b6cc41dfe1a4bb4784136835c",
                },
            },
        },
        windows = {
            source = "https://github.com/josephburnett/jd/releases/download/v${version}/jd-${arch_alias}-windows.exe",
            ["latest"] = { ref = "2.5.0" },
            ["2.5.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "08e078258477b3d981bdfc40987f824f825135d612c90c4f5fdce63fc69f949d",
                    aarch64 = "e6da231d4c3bf4df14cfefe153d5765553cc3a2efe3efaebbe4c2a8820d8c4e5",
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
    return pkginfo.install_file():lower():match("%.exe$") and "jd.exe" or "jd"
end

function installed()
    return payload.present{ executable() }
end

function install()
    local name = executable()
    local target = pkginfo.install_dir() .. "/" .. name
    os.mkdir(pkginfo.install_dir())
    os.cp(pkginfo.install_file(), target)
    if name == "jd" then
        shell.exec({"chmod", "+x", target})
    end
    return payload.require{ name }
end

function config()
    xvm.add("jd")
    return true
end

function uninstall()
    xvm.remove("jd")
    return true
end
