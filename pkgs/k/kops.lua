-- Official standalone kOps binaries; nodeup and cluster assets are not installed.
package = {
    spec = "2",
    name = "kops",
    description = "Production-grade Kubernetes cluster provisioning and management CLI",
    homepage = "https://kops.sigs.k8s.io/",
    authors = {"Kubernetes Authors"},
    maintainers = {"kubernetes"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/kubernetes/kops",
    docs = "https://kops.sigs.k8s.io/getting_started/install/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"kubernetes", "cloud", "tools"},
    keywords = {"kops", "kubernetes", "cluster", "devops"},
    programs = {"kops"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/kubernetes/kops/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/kubernetes/kops/releases/download/${tag}/kops-linux-amd64",
                            aarch64 = "https://github.com/kubernetes/kops/releases/download/${tag}/kops-linux-arm64",
                        },
                        macosx = {
                            x86_64 = "https://github.com/kubernetes/kops/releases/download/${tag}/kops-darwin-amd64",
                            aarch64 = "https://github.com/kubernetes/kops/releases/download/${tag}/kops-darwin-arm64",
                        },
                        windows = {
                            x86_64 = "https://github.com/kubernetes/kops/releases/download/${tag}/kops-windows-amd64",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/kops
                GLOBAL = "https://github.com/kubernetes/kops/releases/download/v${version}/kops-linux-${arch_alias}",
                CN = "https://gitcode.com/xlings-res/kops/releases/download/${version}/kops-linux-${arch_alias}",
            },
            ["latest"] = { ref = "1.37.0" },
            ["1.37.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "5a76fc85ab2adae61c6331cbbcb1f3ad459584dfc34e80969ea6c7851a723c84",
                    aarch64 = "03bb4be7831cbd210279abaa36daca2701882a9d95cfa97434427ac38ccb17e9",
                },
                revision = 1,
            },
        },
        macosx = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/kops
                GLOBAL = "https://github.com/kubernetes/kops/releases/download/v${version}/kops-darwin-${arch_alias}",
                CN = "https://gitcode.com/xlings-res/kops/releases/download/${version}/kops-darwin-${arch_alias}",
            },
            ["latest"] = { ref = "1.37.0" },
            ["1.37.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "fe78f0150d182021b7d2ee3b9b410f68d6797fc072ccd6c96ac88d32ce089c46",
                    aarch64 = "01c021cdf007ae8de8102c067dc3c5eb35d26e5b6f4fd639e4e3f4b2d64746a0",
                },
                revision = 1,
            },
        },
        windows = {
            -- Upstream has no Windows arm64 binary; its amd64 asset has no .exe suffix.
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/kops
                GLOBAL = "https://github.com/kubernetes/kops/releases/download/v${version}/kops-windows-${arch_alias}",
                CN = "https://gitcode.com/xlings-res/kops/releases/download/${version}/kops-windows-${arch_alias}",
            },
            ["latest"] = { ref = "1.37.0" },
            ["1.37.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "0e8ffb18be138fb720d6b9eb414547c3e1d33cbe38e47d8b62ac3b80d0f12d04",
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

local function executable()
    local file = tostring(pkginfo.install_file() or ""):gsub("\\", "/")
    local basename = file:match("([^/]+)$") or ""
    local windows = os.getenv("OS") == "Windows_NT" or basename:match("^kops%-windows%-")
    return windows and "kops.exe" or "kops"
end

function installed()
    return payload.present({ executable() })
end

function install()
    local src = pkginfo.install_file()
    if not os.isfile(src) then
        error("kops: downloaded binary not found at " .. tostring(src))
    end
    local name = executable()
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(src, dir .. "/" .. name)
    if name == "kops" then
        system.exec(string.format([[chmod +x "%s"]], dir .. "/" .. name))
    end
    payload.require({ name })
    return true
end

function config()
    xvm.add("kops", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("kops")
    return true
end
