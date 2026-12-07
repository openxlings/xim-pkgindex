-- User-invoked binaries only: no service, /etc configuration, or daemon startup.
-- Linux container execution uses runc; CNI networking and kernel/cgroup setup
-- are operator choices, not provisioned by this package. Windows containers
-- additionally require the host's Windows Containers feature and privileges.
package = {
    spec = "2",
    name = "containerd",
    description = "Container runtime daemon, ctr client, and runtime shims",
    type = "package",
    homepage = "https://containerd.io",
    repo = "https://github.com/containerd/containerd",
    docs = "https://containerd.io/docs/",
    licenses = { "Apache-2.0" },
    maintainers = { "containerd" },
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools" },
    keywords = { "containers", "oci", "runtime", "kubernetes" },
    -- Common commands; the platform's runtime shim is registered as well.
    programs = { "containerd", "ctr" },
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/containerd/containerd/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/containerd/containerd/releases/download/${tag}/containerd-static-${version}-linux-amd64.tar.gz",
                        aarch64 = "https://github.com/containerd/containerd/releases/download/${tag}/containerd-static-${version}-linux-arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/containerd/containerd/releases/download/${tag}/containerd-${version}-windows-amd64.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/containerd/containerd/releases/download/v${version}/containerd-static-${version}-linux-${arch_alias}.tar.gz",
            deps = { runtime = { "xim:runc" } },
            ["latest"] = { ref = "2.4.3" },
            ["2.4.3"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "3c04696609939393e9943924009ce39177bdf0718d742b35796cb2b42adcbf05",
                    aarch64 = "37ce3afd1cfc9de12b6fa9998867af9c4948003cb12e757fdbabddb9f607680f",
                },
            },
        },
        windows = {
            source = "https://github.com/containerd/containerd/releases/download/v${version}/containerd-${version}-windows-${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.4.3" },
            ["2.4.3"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "5bfd01a0f19604b6d8e06cdeeed5bb9add98eb72c3dc1a13533d0f35ce673966",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local PROGRAMS = { "containerd", "ctr" }

local function shim()
    return pkginfo.platform() == "windows" and "containerd-shim-runhcs-v1" or "containerd-shim-runc-v2"
end

local function required_files()
    local suffix = pkginfo.platform() == "windows" and ".exe" or ""
    return { "containerd" .. suffix, "ctr" .. suffix, shim() .. suffix }
end

-- The upstream developer stress tool raises hard resource limits before even
-- parsing --help/--version. Do not distribute it as a general-purpose command.
local function stress_file()
    return "containerd-stress" .. (pkginfo.platform() == "windows" and ".exe" or "")
end

function installed()
    if os.isfile(pkginfo.install_dir() .. "/" .. stress_file()) then return false end
    return payload.present(required_files()) and pkginfo.version() or false
end

function install()
    payload.unpack { extracted = "bin" }
    os.tryrm(pkginfo.install_dir() .. "/" .. stress_file())
    payload.require(required_files())
    return true
end

function config()
    for _, name in ipairs(PROGRAMS) do
        xvm.add(name, { bindir = pkginfo.install_dir() })
    end
    xvm.add(shim(), { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    for _, name in ipairs(PROGRAMS) do
        xvm.remove(name)
    end
    xvm.remove(shim())
    return true
end
