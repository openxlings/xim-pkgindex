-- Installs only the upstream CLI; cluster access uses the user's existing kubeconfig.
package = {
    spec = "2",
    name = "kail",
    description = "Kubernetes log viewer for matching pods and containers",
    homepage = "https://github.com/boz/kail",
    repo = "https://github.com/boz/kail",
    docs = "https://github.com/boz/kail#readme",
    maintainers = { "boz" },
    licenses = { "MIT" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "kubernetes", "tools" },
    keywords = { "kail", "kubernetes", "logs", "pods" },
    programs = { "kail" },
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/boz/kail/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/boz/kail/releases/download/${tag}/kail_${tag}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/boz/kail/releases/download/${tag}/kail_${tag}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/boz/kail/releases/download/${tag}/kail_${tag}_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/boz/kail/releases/download/${tag}/kail_${tag}_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/boz/kail/releases/download/${tag}/kail_${tag}_windows_amd64.tar.gz",
                        aarch64 = "https://github.com/boz/kail/releases/download/${tag}/kail_${tag}_windows_arm64.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/boz/kail/releases/download/v${version}/kail_v${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.17.4" },
            ["0.17.4"] = { arch_alias = { x86_64 = "amd64", aarch64 = "arm64" }, sha256 = {
                x86_64 = "59faab0c119e1ca30a348c9381ae6592bba529295f7685ed8a7ca24bff3f7e8f",
                aarch64 = "c29c6e69b2ed1a8d8ae1ce00bf5857d2984c820c5c3b83bac9b9f04bc4b372d3",
            } },
        },
        macosx = {
            source = "https://github.com/boz/kail/releases/download/v${version}/kail_v${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.17.4" },
            ["0.17.4"] = { arch_alias = { x86_64 = "amd64", aarch64 = "arm64" }, sha256 = {
                x86_64 = "8edcc22db0d02d5de51bb5bc738d646100acf39e16fe4dff76312170dc38ca3c",
                aarch64 = "61c331113e3cdc40133f4b5f7a200862e281c23af3f6017bb71a71bae83b0caa",
            } },
        },
        windows = {
            source = "https://github.com/boz/kail/releases/download/v${version}/kail_v${version}_windows_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.17.4" },
            ["0.17.4"] = { arch_alias = { x86_64 = "amd64", aarch64 = "arm64" }, sha256 = {
                x86_64 = "e8efa97a6adcfe0ecc472f910e72c82d408ab019d44bde89434fcb4dd6782d51",
                aarch64 = "e3313c1d02ec9192694484cd59ddc59fd8f10d07a89bc551d8dd6e2e6bdaa5ec",
            } },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")
import("xim.pkgindex.winpath")

local function required_files()
    return { pkginfo.platform() == "windows" and "kail.exe" or "kail", "LICENSE.txt", "README.md" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = pkginfo.install_file()
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    -- Every archive is flat: extract this archive, not a shared download directory.
    if pkginfo.platform() == "windows" then
        local root = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
        -- exec-quoting-ok: cmd.exe requires the system tar as the unquoted first token; both paths are quoted
        system.exec(string.format('%s\\System32\\tar.exe -xzf "%s" -C "%s"',
            root, winpath.native(archive), winpath.native(dir)))
    else
        shell.exec({ "tar", "-xzf", archive, "-C", dir })
    end
    return payload.require(required_files())
end

function config()
    xvm.add("kail", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("kail")
    return true
end
