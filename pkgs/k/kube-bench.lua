-- Official v0.16.0 archives contain the binary and the complete cfg/ tree
-- (288 files, identical across the four supported release assets).
-- Keep the upstream binary unwrapped: its compiled default config directory is
-- not inside the subos. Pass --config-dir "<install_dir>/cfg" when invoking it;
-- config() prints the exact installed path. Nothing is written to /etc.

package = {
    spec = "2",
    name = "kube-bench",
    description = "Check Kubernetes deployments against CIS security benchmarks",
    homepage = "https://github.com/aquasecurity/kube-bench",
    repo = "https://github.com/aquasecurity/kube-bench",
    docs = "https://github.com/aquasecurity/kube-bench/blob/main/docs/running.md",
    maintainers = {"aquasecurity"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"kubernetes", "security", "tools"},
    keywords = {"kube-bench", "kubernetes", "cis", "security", "audit"},
    programs = {"kube-bench"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/aquasecurity/kube-bench/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/aquasecurity/kube-bench/releases/download/${tag}/kube-bench_${version}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/aquasecurity/kube-bench/releases/download/${tag}/kube-bench_${version}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/aquasecurity/kube-bench/releases/download/${tag}/kube-bench_${version}_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/aquasecurity/kube-bench/releases/download/${tag}/kube-bench_${version}_darwin_arm64.tar.gz",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/aquasecurity/kube-bench/releases/download/v${version}/kube-bench_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.16.0" },
            ["0.16.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "82dbc7e598740dc9344d41f8ad0b8210d57c4c00bdb2c5f1d8a69a2b98baddcf",
                    aarch64 = "64500561f5fcaa3f86fe951ed26bbfc28f7bbf3d2eac13843abfd2924955d10b",
                },
            },
        },
        macosx = {
            source = "https://github.com/aquasecurity/kube-bench/releases/download/v${version}/kube-bench_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.16.0" },
            ["0.16.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "0c1d7acaa459073e73f2754812dada5f4eb97c057a9929de52c81c8d37b726be",
                    aarch64 = "88562c03fbffafb2c46de935573a4778c0cfa7cce234bdfeb370a9d5d3b8120a",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.log")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

-- The executable alone is not a usable installation. Check both the global
-- configuration and the current upstream CIS benchmark's configuration/targets.
local required_files = {
    "kube-bench",
    "cfg/config.yaml",
    "cfg/cis-1.12/config.yaml",
    "cfg/cis-1.12/master.yaml",
    "cfg/cis-1.12/node.yaml",
}

function installed()
    return payload.present(required_files)
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" or not os.isfile(archive) then
        error("kube-bench: release archive is required to preserve the complete cfg tree")
    end
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    -- The archive has no wrapper directory. Extract every member, rather than
    -- moving only the executable out of the shared download directory.
    system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
    payload.require(required_files)
    system.exec(string.format('chmod +x "%s/kube-bench"', dir))
    return true
end

function config()
    xvm.add("kube-bench", { bindir = pkginfo.install_dir() })
    log.info('kube-bench: pass --config-dir "%s/cfg" (upstream binary; no config wrapper)',
             pkginfo.install_dir())
    return true
end

function uninstall()
    xvm.remove("kube-bench")
    return true
end
