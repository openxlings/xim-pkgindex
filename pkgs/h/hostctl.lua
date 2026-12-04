-- Upstream hostctl v1.1.4 assets, verified against its shared checksums file.
-- The fixed updater expects one `.sha256` sidecar per asset; upstream publishes
-- a single checksums.txt covering all releases, so keep updates manual until
-- that format is supported rather than claiming an unverifiable auto-update.
package = {
    spec = "2",
    name = "hostctl",
    description = "Manage hosts-file profiles from the command line",
    homepage = "https://guumaster.github.io/hostctl/",
    authors = {"guumaster"},
    licenses = {"MIT"},
    repo = "https://github.com/guumaster/hostctl",
    docs = "https://guumaster.github.io/hostctl/docs/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "network", "system"},
    keywords = {"hosts", "profiles", "network", "cli"},
    programs = {"hostctl"},
    xvm_enable = true,
    ci = { mirror = true },

    xpm = {
        linux = {
            ["latest"] = { ref = "1.1.4" },
            ["1.1.4"] = {
                x86_64 = {
                    url = "https://github.com/guumaster/hostctl/releases/download/v1.1.4/hostctl_1.1.4_linux_64-bit.tar.gz",
                    sha256 = "f4ec3c9f9d54633511251834ce98d409464fb1c0d970f9c865a880e1160db30f",
                },
                aarch64 = {
                    url = "https://github.com/guumaster/hostctl/releases/download/v1.1.4/hostctl_1.1.4_linux_arm64.tar.gz",
                    sha256 = "9b3053ac8a0c7de535c07979d1e76b2c5cbeeb44434d2335d3e0c3e776121a9c",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "1.1.4" },
            ["1.1.4"] = {
                x86_64 = {
                    url = "https://github.com/guumaster/hostctl/releases/download/v1.1.4/hostctl_1.1.4_macOS_64-bit.tar.gz",
                    sha256 = "f55d36af4223dbf55f7402b3074a4861e5dc63097ccb8f6a91b7f2acc1036cfe",
                },
                aarch64 = {
                    url = "https://github.com/guumaster/hostctl/releases/download/v1.1.4/hostctl_1.1.4_macOS_arm64.tar.gz",
                    sha256 = "151f19dd77403cce20760ca97bf27d9b5a20b93e0b32f5caf62c5089e1648d4b",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "1.1.4" },
            ["1.1.4"] = {
                x86_64 = {
                    url = "https://github.com/guumaster/hostctl/releases/download/v1.1.4/hostctl_1.1.4_windows_64-bit.zip",
                    sha256 = "81a1f26f70ee7c60a3e1c6d50f745b538086168a591bef5d8e330d21cedc32aa",
                },
                aarch64 = {
                    url = "https://github.com/guumaster/hostctl/releases/download/v1.1.4/hostctl_1.1.4_windows_arm64.zip",
                    sha256 = "98c130eb695be6e1ae039ae7db40f5452a044a67932c821e42476b86f18ee583",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")


function installed()
    return payload.present({"hostctl"}) or payload.present({"hostctl.exe"})
end

function install()
    local archive = tostring(pkginfo.install_file() or ""):gsub("\\", "/")
    local is_windows = archive:match("%.zip$") ~= nil
    local dir = pkginfo.install_dir()
    if is_windows then
        payload.unpack{}
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({"tar", "-xzf", archive, "-C", dir})
    end
    return payload.require(is_windows and {"hostctl.exe"} or {"hostctl"})
end

function config()
    xvm.add("hostctl")
    return true
end

function uninstall()
    xvm.remove("hostctl")
    return true
end
