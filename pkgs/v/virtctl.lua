-- virtctl: standalone KubeVirt command-line client, not a cluster installer.
--
-- v1.10.0 also publishes Linux s390x binaries, which are outside xlings'
-- supported architectures. The usable xlings assets are Linux amd64/arm64,
-- macOS amd64/arm64, and Windows amd64. Checksums are
-- GitHub's official release-asset digests; Linux amd64 was downloaded and
-- compared locally with sha256sum. Install only virtctl; this documented
-- client-only version command provides an offline smoke test.

package = {
    spec = "2",
    name = "virtctl",
    description = "KubeVirt command-line client for managing virtual machines",
    homepage = "https://kubevirt.io/",
    authors = {"KubeVirt Authors"},
    maintainers = {"KubeVirt Authors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/kubevirt/kubevirt",
    docs = "https://kubevirt.io/user-guide/user_workloads/virtctl_client_tool/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"kubernetes", "virtualization", "devops", "tools"},
    keywords = {"virtctl", "kubevirt", "kubernetes", "virtual-machines", "kvm"},
    programs = {"virtctl"},
    xvm_enable = true,

    -- Only the upstream GLOBAL release source is declared; no byte-equivalent
    -- regional mirror was verified.
    extensions = {
        autoupdate = {
            source = "https://github.com/kubevirt/kubevirt/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/kubevirt/kubevirt/releases/download/v${version}/virtctl-v${version}-linux-amd64",
                            aarch64 = "https://github.com/kubevirt/kubevirt/releases/download/v${version}/virtctl-v${version}-linux-arm64",
                        },
                        macosx = {
                            x86_64 = "https://github.com/kubevirt/kubevirt/releases/download/v${version}/virtctl-v${version}-darwin-amd64",
                            aarch64 = "https://github.com/kubevirt/kubevirt/releases/download/v${version}/virtctl-v${version}-darwin-arm64",
                        },
                        windows = {
                            x86_64 = "https://github.com/kubevirt/kubevirt/releases/download/v${version}/virtctl-v${version}-windows-amd64.exe",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/kubevirt/kubevirt/releases/download/v${version}/virtctl-v${version}-linux-${arch_alias}",
            ["latest"] = { ref = "1.10.0" },
            ["1.10.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "a46a344917e7131c5bdebcc186804b16127b9b6606525e39beacfbb9e326e737",
                    aarch64 = "4295a93ec83fef3a236fdc2e2aa2bd45eebafc43070411f370678a21399984a5",
                },
            },
        },
        macosx = {
            source = "https://github.com/kubevirt/kubevirt/releases/download/v${version}/virtctl-v${version}-darwin-${arch_alias}",
            ["latest"] = { ref = "1.10.0" },
            ["1.10.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "d3922c0cee0e00a1c72321671316978feafa7db705fa808a6d555664fd0f0715",
                    aarch64 = "1b740833a3c688843e21cd6edf29c7a31bb67b15848bc55b35e3d70fbb12a2f7",
                },
            },
        },
        windows = {
            source = "https://github.com/kubevirt/kubevirt/releases/download/v${version}/virtctl-v${version}-windows-amd64.exe",
            ["latest"] = { ref = "1.10.0" },
            ["1.10.0"] = {
                sha256 = {
                    x86_64 = "6ca7456237aebb5f76ebab1e310f19064b0acafb1c6afde80f68463e8f0b9822",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.shell")

local function executable_path()
    local dir = pkginfo.install_dir()
    if os.isfile(dir .. "/virtctl") then return dir .. "/virtctl" end
    if os.isfile(dir .. "/virtctl.exe") then return dir .. "/virtctl.exe" end
    return nil
end

function installed()
    return executable_path() ~= nil
end

function install()
    local source = tostring(pkginfo.install_file() or "")
    local windows = source:match("%.exe$") ~= nil
    local name = windows and "virtctl.exe" or "virtctl"
    local dir = pkginfo.install_dir()
    local target = dir .. "/" .. name

    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.cp(source, target)
    if not windows then
        shell.exec({"chmod", "+x", target})
    end
    if not os.isfile(target) then
        error("virtctl: installed executable is missing: " .. target)
    end
    return true
end

function config()
    xvm.add("virtctl", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("virtctl")
    return true
end
