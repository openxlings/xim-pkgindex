package = {
    spec = "2",
    name = "kubeshark",
    description = "Kubernetes network observability command-line client",
    homepage = "https://kubeshark.com",
    repo = "https://github.com/kubeshark/kubeshark",
    docs = "https://docs.kubeshark.com",
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"kubernetes", "network", "tools"},
    keywords = {"kubeshark", "kubernetes", "observability", "traffic"},
    programs = {"kubeshark"},
    xvm_enable = true,

    -- CLI only: no cluster access or deployment during installation. The CLI
    -- embeds Kubernetes/Helm clients; kubectl and helm executables are not
    -- required for offline commands. Cluster operations need user credentials
    -- and explicit invocation, and may download charts/container images.
    extensions = {
        autoupdate = {
            source = "https://github.com/kubeshark/kubeshark/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/kubeshark/kubeshark/releases/download/${tag}/kubeshark_linux_amd64",
                            aarch64 = "https://github.com/kubeshark/kubeshark/releases/download/${tag}/kubeshark_linux_arm64",
                        },
                        macosx = {
                            x86_64 = "https://github.com/kubeshark/kubeshark/releases/download/${tag}/kubeshark_darwin_amd64",
                            aarch64 = "https://github.com/kubeshark/kubeshark/releases/download/${tag}/kubeshark_darwin_arm64",
                        },
                        windows = {
                            x86_64 = "https://github.com/kubeshark/kubeshark/releases/download/${tag}/kubeshark.exe",
                        },
                    },
                },
            },
        },
    },

    -- Official standalone executables, not archives or MCP bundles.
    xpm = {
        linux = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/kubeshark
                GLOBAL = "https://github.com/kubeshark/kubeshark/releases/download/v${version}/kubeshark_linux_${arch_alias}",
                CN = "https://gitcode.com/xlings-res/kubeshark/releases/download/${version}/kubeshark_linux_${arch_alias}",
            },
            ["latest"] = { ref = "53.6.0" },
            ["53.6.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "c805fe70335ea9f4d1da6e2fe061541dfd727baeede1075981da178d6c80b537",
                    aarch64 = "5afdd92e413d2a11b4fbdc0d20ded4013cd74770fbb038103be7154f9cc3826e",
                },
                revision = 1,
            },
        },
        macosx = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/kubeshark
                GLOBAL = "https://github.com/kubeshark/kubeshark/releases/download/v${version}/kubeshark_darwin_${arch_alias}",
                CN = "https://gitcode.com/xlings-res/kubeshark/releases/download/${version}/kubeshark_darwin_${arch_alias}",
            },
            ["latest"] = { ref = "53.6.0" },
            ["53.6.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "72cec0a3a7e439304a34973d1bbddd54e7c1171019e6c71afb69c5069b9663f0",
                    aarch64 = "aac4f21a1ddf8a3c2e7f5a353553d982ea1b004767256bf132ff568b344f9126",
                },
                revision = 1,
            },
        },
        windows = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/kubeshark
                GLOBAL = "https://github.com/kubeshark/kubeshark/releases/download/v${version}/kubeshark.exe",
                CN = "https://gitcode.com/xlings-res/kubeshark/releases/download/${version}/kubeshark.exe",
            },
            ["latest"] = { ref = "53.6.0" },
            ["53.6.0"] = {
                sha256 = {
                    x86_64 = "9ef199cddce8a9bb930898fa39744bdb777cb71b437d5e0476cabc5f1e522451",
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
    local base = file:match("([^/]+)$") or ""
    return (base:lower():match("%.exe$") or os.getenv("OS") == "Windows_NT")
        and "kubeshark.exe" or "kubeshark"
end

function installed()
    return payload.present({ executable() })
end

function install()
    local source = pkginfo.install_file()
    if not os.isfile(source) then
        error("kubeshark: downloaded executable missing at " .. tostring(source))
    end
    local exe = executable()
    local target = pkginfo.install_dir() .. "/" .. exe
    fs.mkdir_p(pkginfo.install_dir())
    os.mv(source, target)
    if exe ~= "kubeshark.exe" then
        system.exec(string.format('chmod +x "%s"', target))
    end
    payload.require({ exe })
    return true
end

function config()
    xvm.add("kubeshark", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("kubeshark")
    return true
end
