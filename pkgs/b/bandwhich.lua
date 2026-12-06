-- Official imsnif/bandwhich v0.23.1 assets, downloaded and SHA256-hashed on
-- 2026-11-29. Upstream publishes neither asset digests nor checksum sidecars.
-- Archives are flat: bandwhich plus assets/ (manual and shell completions).
-- Linux musl binaries have no ELF interpreter or DT_NEEDED dependencies;
-- macOS binaries import only Apple system libraries/frameworks (and use the
-- system lsof for process attribution). No third-party runtime is required.
-- Windows is intentionally omitted: its executable imports packet.dll and
-- requires a separately installed packet-capture driver (Npcap/WinPcap).
-- Installation never captures traffic, elevates privileges, grants file
-- capabilities, installs drivers, or changes system/shell configuration.
-- Actual monitoring requires capture permissions explicitly granted by the
-- user; see https://github.com/imsnif/bandwhich#post-install-linux and the
-- bundled assets/bandwhich.1 manual. Shell completions are kept, not activated.
package = {
    spec = "2",
    name = "bandwhich",
    description = "Terminal network utilization monitor by process, connection and remote address",
    homepage = "https://github.com/imsnif/bandwhich",
    authors = {"Aram Drevekenin", "bandwhich contributors"},
    licenses = {"MIT"},
    repo = "https://github.com/imsnif/bandwhich",
    docs = "https://github.com/imsnif/bandwhich#usage",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "network", "monitoring"},
    keywords = {"bandwhich", "bandwidth", "network", "process", "terminal"},
    programs = {"bandwhich"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/imsnif/bandwhich/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/imsnif/bandwhich/releases/download/${tag}/bandwhich-${tag}-x86_64-unknown-linux-musl.tar.gz",
                        aarch64 = "https://github.com/imsnif/bandwhich/releases/download/${tag}/bandwhich-${tag}-aarch64-unknown-linux-musl.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/imsnif/bandwhich/releases/download/${tag}/bandwhich-${tag}-x86_64-apple-darwin.tar.gz",
                        aarch64 = "https://github.com/imsnif/bandwhich/releases/download/${tag}/bandwhich-${tag}-aarch64-apple-darwin.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/bandwhich
                GLOBAL = "https://github.com/imsnif/bandwhich/releases/download/v${version}/bandwhich-v${version}-${arch}-unknown-linux-musl.tar.gz",
                CN = "https://gitcode.com/xlings-res/bandwhich/releases/download/${version}/bandwhich-v${version}-${arch}-unknown-linux-musl.tar.gz",
            },
            ["latest"] = { ref = "0.23.1" },
            ["0.23.1"] = { sha256 = {
                x86_64 = "fec93e01c393cd3ef8aa168a675dffb8fa4841d5fd93390b5d14f238ae29e59c",
                aarch64 = "6bbf084e5280a1a10833b8f466728ff428a7d637282c0487d6fcda0c4781357a",
            },
            revision = 1,
        },
        },
        macosx = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/bandwhich
                GLOBAL = "https://github.com/imsnif/bandwhich/releases/download/v${version}/bandwhich-v${version}-${arch}-apple-darwin.tar.gz",
                CN = "https://gitcode.com/xlings-res/bandwhich/releases/download/${version}/bandwhich-v${version}-${arch}-apple-darwin.tar.gz",
            },
            ["latest"] = { ref = "0.23.1" },
            ["0.23.1"] = { sha256 = {
                x86_64 = "d4c8f25b997c3f1ad807f251db1d3a0ac53cfcc4d98757d6932360316789ff29",
                aarch64 = "3b440e6a48c94c2ca7507d45f769d8e97fe9069bafa6f718b045a185addfad36",
            },
            revision = 1,
        },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.log")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

local files = {
    "bandwhich", "assets/bandwhich.1", "assets/bandwhich.bash",
    "assets/bandwhich.fish", "assets/bandwhich.elv", "assets/_bandwhich",
    "assets/_bandwhich.ps1",
}

function installed()
    return payload.present(files)
end

function install()
    -- These archives have no wrapper directory; extract into the package's
    -- own directory rather than moving files out of the shared extraction area.
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    shell.exec({"tar", "-xzf", pkginfo.install_file(), "-C", dir})
    return payload.require(files)
end

function config()
    xvm.add("bandwhich", { bindir = pkginfo.install_dir() })
    log.warn("bandwhich: packet capture requires user-granted privileges; no capabilities or drivers were installed. See https://github.com/imsnif/bandwhich#post-install-linux")
    return true
end

function uninstall()
    xvm.remove("bandwhich")
    return true
end
