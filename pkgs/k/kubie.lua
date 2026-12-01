-- Kubie: independent Kubernetes contexts and namespaces for each shell.
-- sbstp/kubie redirects to kubie-org/kubie. Verified v0.28.0 on 2026-12-01:
-- all four raw executable SHA256 values match the upstream release API asset
-- digests and independently downloaded bytes. Linux binaries are static ELF;
-- macOS binaries are Mach-O. Upstream does not publish a Windows executable.
-- Install only the CLI: never change kubeconfigs, shell profiles or completions,
-- invoke self-update, start a shell, or contact a Kubernetes cluster.
package = {
    spec = "2",
    name = "kubie",
    description = "Independent Kubernetes context and namespace switching for each shell",
    homepage = "https://github.com/kubie-org/kubie",
    maintainers = {"https://github.com/kubie-org/kubie/graphs/contributors"},
    licenses = {"Zlib"},
    repo = "https://github.com/kubie-org/kubie",
    docs = "https://github.com/kubie-org/kubie#usage",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"kubernetes", "cli", "tools"},
    keywords = {"kubie", "kubernetes", "kubeconfig", "context", "namespace"},
    programs = {"kubie"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/kubie-org/kubie/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/kubie-org/kubie/releases/download/${tag}/kubie-linux-amd64",
                        aarch64 = "https://github.com/kubie-org/kubie/releases/download/${tag}/kubie-linux-arm64",
                    },
                    macosx = {
                        x86_64 = "https://github.com/kubie-org/kubie/releases/download/${tag}/kubie-darwin-amd64",
                        aarch64 = "https://github.com/kubie-org/kubie/releases/download/${tag}/kubie-darwin-arm64",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/kubie-org/kubie/releases/download/v${version}/kubie-linux-${arch_alias}",
            latest = { ref = "0.28.0" },
            ["0.28.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "73c33bf140e3a6bf4cb603c371d1189f5bcce85ccc4e48fcfef9cd64642ffead",
                    aarch64 = "04e85711d515d2a81998677d2cdfd6e3d8943dd050b6cd1a5d29ee837b47913e",
                },
            },
        },
        macosx = {
            source = "https://github.com/kubie-org/kubie/releases/download/v${version}/kubie-darwin-${arch_alias}",
            latest = { ref = "0.28.0" },
            ["0.28.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "5d1ea93a84a75c955b99c2486a95a74d7be7d28825c3ecc3c951453a398a1165",
                    aarch64 = "d5e757c5cc608fefb7450dd4d395aaf9fc6a52f194af220c9a1fe7ed38570960",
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

function installed()
    return payload.present { "kubie" }
end

function install()
    local source = pkginfo.install_file()
    local target = pkginfo.install_dir() .. "/kubie"
    if not os.isfile(source) then
        error("kubie: downloaded raw executable not found at " .. tostring(source))
    end
    os.tryrm(pkginfo.install_dir())
    fs.mkdir_p(pkginfo.install_dir())
    os.mv(source, target)
    system.exec(string.format([[chmod +x "%s"]], target))
    payload.require { "kubie" }
    return true
end

function config()
    xvm.add("kubie", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("kubie")
    return true
end
