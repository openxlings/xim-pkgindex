-- k0s — Kubernetes distribution and cluster lifecycle CLI.
-- The package installs only the upstream raw Linux executable. It does not
-- install or start a cluster; those actions require separate administrator
-- privileges and are intentionally outside this package's lifecycle hooks.
--
-- Release v1.37.2+k0s.1 assets and SHA-256 values are from upstream's
-- sha256sums.txt. Linux x86_64 and aarch64 raw ELF executables are published;
-- no macOS binary is included in this package.
package = {
    spec = "2",
    name = "k0s",
    description = "An open source Kubernetes distribution and cluster lifecycle CLI",
    homepage = "https://k0sproject.io/",
    authors = {"Mirantis"},
    maintainers = {"k0sproject"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/k0sproject/k0s",
    docs = "https://docs.k0sproject.io/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"kubernetes", "k8s", "cli", "devops", "tools"},
    keywords = {"k0s", "kubernetes", "k8s", "cluster", "cli"},
    programs = {"k0s"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/k0sproject/k0s/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/k0sproject/k0s/releases/download/${tag}/k0s-${tag}-amd64",
                        aarch64 = "https://github.com/k0sproject/k0s/releases/download/${tag}/k0s-${tag}-arm64",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            latest = { ref = "1.37.2+k0s.1" },
            ["1.37.2+k0s.1"] = {
                x86_64 = {
                    url = "https://github.com/k0sproject/k0s/releases/download/v1.37.2%2Bk0s.1/k0s-v1.37.2%2Bk0s.1-amd64",
                    sha256 = "4770cf89ff45e43292819f6e3a02a25a453bc750c777f6f7ad2de335f3f41df5",
                },
                aarch64 = {
                    url = "https://github.com/k0sproject/k0s/releases/download/v1.37.2%2Bk0s.1/k0s-v1.37.2%2Bk0s.1-arm64",
                    sha256 = "d04426041ef9ac002b957fbf43fc36dd736398147db7589fad53687753bedd52",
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

local function executable_path()
    return pkginfo.install_dir() .. "/k0s"
end

function installed()
    return payload.present { "k0s" }
end

function install()
    local src = pkginfo.install_file()
    local target = executable_path()
    if not os.isfile(src) then
        error("k0s: downloaded raw executable not found at " .. tostring(src))
    end

    os.tryrm(pkginfo.install_dir())
    fs.mkdir_p(pkginfo.install_dir())
    os.mv(src, target)
    system.exec(string.format([[chmod +x "%s"]], target))
    payload.require { "k0s" }
    return true
end

function config()
    xvm.add("k0s", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("k0s")
    return true
end

