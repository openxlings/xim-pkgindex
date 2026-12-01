-- Official binaries only: no self-install, plugin-index bootstrap, or profile edits.
-- Git is needed for plugin-index operations. macOS is not supported until the
-- index supplies macOS Git. kubectl is optional when invoking krew directly;
-- kubectl-krew supplies its normal plugin entry point.
package = {
    spec = "2",
    name = "krew",
    description = "Find and install kubectl plugins",
    homepage = "https://krew.sigs.k8s.io",
    repo = "https://github.com/kubernetes-sigs/krew",
    docs = "https://krew.sigs.k8s.io/docs/",
    maintainers = { "kubernetes-sigs" },
    licenses = { "Apache-2.0" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "kubernetes", "tools" },
    keywords = { "krew", "kubectl", "plugins", "kubernetes" },
    programs = { "krew", "kubectl-krew" },
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/kubernetes-sigs/krew/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/kubernetes-sigs/krew/releases/download/${tag}/krew-linux_amd64.tar.gz",
                        aarch64 = "https://github.com/kubernetes-sigs/krew/releases/download/${tag}/krew-linux_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/kubernetes-sigs/krew/releases/download/${tag}/krew-windows_amd64.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        source = "https://github.com/kubernetes-sigs/krew/releases/download/v${version}/krew-${os}_${arch_alias}.tar.gz",
        linux = {
            deps = { runtime = { "xim:git" } },
            ["latest"] = { ref = "0.5.0" },
            ["0.5.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "5d5a221fffdf331d1c5c68d9917530ecd102e0def5b5a6d62eeed1c404efb28a",
                    aarch64 = "ab7a98b992424e76b6c162f8b67fb76c4b1e243598aa2807bdf226752f964548",
                },
            },
        },
        windows = {
            deps = { runtime = { "xim:git" } },
            ["latest"] = { ref = "0.5.0" },
            ["0.5.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "1fbbb665b61d8a42246818eca47b160f1eab20fe9a3673974d1f28a73bcaddf7",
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
import("xim.pkgindex.winpath")

function installed()
    return payload.present({ "krew", "LICENSE" })
        or payload.present({ "krew.exe", "LICENSE" })
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local binary = assert(archive:match("/(krew%-[^/]+)%.tar%.gz$"), "krew: unrecognized archive name")
    local windows = binary:match("^krew%-windows_") ~= nil
    local dir = pkginfo.install_dir()
    local executable = windows and "krew.exe" or "krew"
    if windows then binary = binary .. ".exe" end

    os.tryrm(dir)
    fs.mkdir_p(dir)
    -- Flat archives carry a platform-suffixed executable. Extract this archive
    -- only, then normalize its real filename before registering either route.
    if windows then
        local root = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
        -- exec-quoting-ok: like payload.unpack, cmd.exe needs the system tar as its unquoted first token; archive and destination are quoted
        system.exec(string.format('%s\\System32\\tar.exe -xzf "%s" -C "%s"',
            root, winpath.native(archive), winpath.native(dir)))
    else
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
    end
    payload.require({ binary, "LICENSE" })
    os.mv(dir .. "/" .. binary, dir .. "/" .. executable)
    payload.require({ executable, "LICENSE" })
    return true
end

function config()
    xvm.add("krew", { bindir = pkginfo.install_dir() })
    xvm.add("kubectl-krew", { bindir = pkginfo.install_dir(), alias = "krew" })
    return true
end

function uninstall()
    xvm.remove("kubectl-krew")
    xvm.remove("krew")
    return true
end
