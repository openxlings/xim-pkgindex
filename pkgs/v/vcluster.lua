-- vcluster CLI from the official loft-sh/vcluster release.
-- SHA-256 values were checked against checksums.txt and GitHub release asset digests;
-- vcluster-linux-amd64 was also downloaded and hashed locally.
package = {
    spec = "2",

    name = "vcluster",
    description = "CLI for creating and managing virtual Kubernetes clusters",
    homepage = "https://www.vcluster.com",
    authors = {"Loft Labs"},
    maintainers = {"https://github.com/loft-sh/vcluster/graphs/contributors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/loft-sh/vcluster",
    docs = "https://www.vcluster.com/docs",


    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cloud", "kubernetes", "cli", "tools"},
    keywords = {"vcluster", "kubernetes", "virtual-clusters"},

    programs = {"vcluster"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/loft-sh/vcluster/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/loft-sh/vcluster/releases/download/${tag}/vcluster-linux-amd64",
                            aarch64 = "https://github.com/loft-sh/vcluster/releases/download/${tag}/vcluster-linux-arm64",
                        },
                        macosx = {
                            x86_64 = "https://github.com/loft-sh/vcluster/releases/download/${tag}/vcluster-darwin-amd64",
                            aarch64 = "https://github.com/loft-sh/vcluster/releases/download/${tag}/vcluster-darwin-arm64",
                        },
                        windows = {
                            x86_64 = "https://github.com/loft-sh/vcluster/releases/download/${tag}/vcluster-windows-amd64.exe",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/vcluster
                GLOBAL = "https://github.com/loft-sh/vcluster/releases/download/v${version}/vcluster-linux-${arch_alias}",
                CN = "https://gitcode.com/xlings-res/vcluster/releases/download/${version}/vcluster-linux-${arch_alias}",
            },
            ["latest"] = { ref = "0.38.0" },
            ["0.38.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "a27849d95f6565fb0eaf452f593b17628116201dd054cde6d83354afac6f89e5",
                    aarch64 = "84dd7a34b10d44c28bf48989c607e3bcb434042ca18bd62788f844f459d091d4",
                },
                revision = 1,
            },
        },
        macosx = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/vcluster
                GLOBAL = "https://github.com/loft-sh/vcluster/releases/download/v${version}/vcluster-darwin-${arch_alias}",
                CN = "https://gitcode.com/xlings-res/vcluster/releases/download/${version}/vcluster-darwin-${arch_alias}",
            },
            ["latest"] = { ref = "0.38.0" },
            ["0.38.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "b73702c314324e97cfb1e6d6bcf3a7df1493cbd4f966c0baf4b565ea13189506",
                    aarch64 = "0847d70295fa360d08807b446eb2d85257151d838a1750d4959789ec43b5bed3",
                },
                revision = 1,
            },
        },
        windows = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/vcluster
                GLOBAL = "https://github.com/loft-sh/vcluster/releases/download/v${version}/vcluster-windows-${arch_alias}.exe",
                CN = "https://gitcode.com/xlings-res/vcluster/releases/download/${version}/vcluster-windows-${arch_alias}.exe",
            },
            ["latest"] = { ref = "0.38.0" },
            ["0.38.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "99ed6f02d3c9503cc08712d28f88cc2fe9bd1845e39ff2704b4b446f7e049309",
                },
                revision = 1,
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.shell")

local function executable_name()
    return os.getenv("OS") == "Windows_NT" and "vcluster.exe" or "vcluster"
end

function installed()
    return os.isfile(pkginfo.install_dir() .. "/" .. executable_name())
end

function install()
    local input = tostring(pkginfo.install_file() or "")
    if input == "" or not os.isfile(input) then
        error("vcluster: downloaded CLI binary is missing")
    end

    local dir = pkginfo.install_dir()
    local exe = executable_name()
    local destination = dir .. "/" .. exe
    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(input, destination)
    if exe == "vcluster" then
        shell.exec({"chmod", "+x", destination})
    end

    if not os.isfile(destination) then
        error("vcluster: CLI binary was not installed at " .. destination)
    end
    return true
end

function config()
    xvm.add("vcluster", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("vcluster")
    return true
end
