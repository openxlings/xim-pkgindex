package = {
    spec = "2",
    name = "k3s",
    description = "Lightweight Kubernetes distribution in a standalone binary",
    homepage = "https://k3s.io",
    repo = "https://github.com/k3s-io/k3s",
    docs = "https://docs.k3s.io",
    licenses = {"Apache-2.0"},

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"devops", "kubernetes", "containers", "tools"},
    keywords = {"kubernetes", "k3s", "cluster", "container", "server"},
    programs = {"k3s"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/k3s-io/k3s/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/k3s-io/k3s/releases/download/${tag}/k3s",
                            aarch64 = "https://github.com/k3s-io/k3s/releases/download/${tag}/k3s-arm64",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/k3s-io/k3s/releases/download/v${version}/${arch_alias}",
            ["latest"] = { ref = "1.37.2+k3s1" },
            ["1.37.2+k3s1"] = {
                arch_alias = { x86_64 = "k3s", aarch64 = "k3s-arm64" },
                sha256 = {
                    x86_64 = "265b3ee6a3198ef14033c63ef46cbb32370d83795199fb6d1b01f21575eddbda",
                    aarch64 = "a779ccf1e5e2e33a62f5a29c2f1c0bbf99431e100579d4c10f0aa0742a6aa84b",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.system")

-- Upstream release assets are bare Linux executables (`k3s` for amd64 and
-- `k3s-arm64` for arm64), not archives. The package manager stores plain
-- downloads without executable permissions, so set the bit after moving the
-- binary into its payload. This hook only installs the binary; it does not
-- install or start a service and does not write host configuration.
function install()
    local install_dir = pkginfo.install_dir()
    os.tryrm(install_dir)
    os.mkdir(install_dir)

    local target = install_dir .. "/k3s"
    os.mv(pkginfo.install_file(), target)
    system.exec(string.format([[chmod +x "%s"]], target))
    assert(os.isfile(target), "k3s: missing installed executable")
    return true
end

function config()
    local bindir = pkginfo.install_dir()
    assert(os.isfile(bindir .. "/k3s"), "k3s: executable is missing from " .. bindir)
    xvm.add("k3s", { bindir = bindir })
    return true
end

function uninstall()
    xvm.remove("k3s")
    return true
end
