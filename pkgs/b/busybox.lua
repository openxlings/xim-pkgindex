package = {
    spec = "1",

    name = "busybox",
    description = "The Swiss Army Knife of Embedded Linux — single static binary providing 400+ POSIX utilities",
    homepage = "https://busybox.net",
    authors = {"Erik Andersen", "Rob Landley", "Denys Vlasenko"},
    licenses = {"GPL-2.0-only"},
    repo = "https://git.busybox.net/busybox",
    docs = "https://busybox.net/about.html",

    -- xim pkg info
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"system", "shell", "cli", "utilities"},
    keywords = {"busybox", "shell", "ash", "coreutils", "embedded", "static"},

    -- Upstream ships a single static-musl binary that bundles 400+ applets
    -- (sh, ls, cat, awk, grep, …). Each applet is invoked by argv[0]
    -- dispatch — `busybox ls /tmp` works, and so does a `ls` symlink that
    -- points at busybox. We declare only `busybox`: a home's PATH does not
    -- gain `ls`. The payload carries a link per applet (install()), which
    -- is what a root's /usr/bin is made from.
    programs = {"busybox"},
    xvm_enable = true,

    -- 1.35.0 is Linux's alone: the image begins with 1.37.0.
    platform_versions_diverge = true,

    -- The /downloads/binaries/<ver>-x86_64-linux-musl/busybox URL is a
    -- bare ELF — statically linked against musl, stripped, no glibc/musl
    -- runtime needed at the user side. xlings's is_archive_ predicate
    -- (filename suffix check) will treat it as a non-archive payload, so
    -- it lands as-is in the runtime download dir; install() moves it.
    --
    -- Upstream has published no binary since 1.35.0 (January 2022). From
    -- 1.37.0 on both are built by this index (tools/res/build.sh:
    -- defconfig, static, musl), with every character a UTF-8 terminal can
    -- show: 1.35.0 writes `?` for each beyond 767.
    xpm = {
        linux = {
            ["latest"] = { ref = "1.37.0" },
            ["1.37.0"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/busybox/releases/download/1.37.0/busybox-1.37.0-linux-x86_64",
                        CN     = "https://gitcode.com/xlings-res/busybox/releases/download/1.37.0/busybox-1.37.0-linux-x86_64",
                    },
                    sha256 = "0369ecd3ef5f0bca0d485115eb9a7bae3b39ee7252ff3fc0ef86d7faf686cc2f",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/busybox/releases/download/1.37.0/busybox-1.37.0-linux-aarch64",
                        CN     = "https://gitcode.com/xlings-res/busybox/releases/download/1.37.0/busybox-1.37.0-linux-aarch64",
                    },
                    sha256 = "8817a6d76de460b7f170822dbd1d78bda8f2b8de630242293c83c30212b9c79f",
                },
            },
            ["1.35.0"] = {
                -- 1: the payload's bin/ carries a relative link per applet
                -- (see install()).
                -- 2: x86_64 gains a CN leg (the same bytes on xlings-res's
                -- GitCode); a published entry changes only with its revision.
                revision = 2,
                floor = 1,
                x86_64 = {
                    url = {
                        GLOBAL = "https://busybox.net/downloads/binaries/1.35.0-x86_64-linux-musl/busybox",
                        CN     = "https://gitcode.com/xlings-res/busybox/releases/download/1.35.0/busybox-1.35.0-linux-x86_64",
                    },
                    sha256 = "6e123e7f3202a8c1e9b1f94d8941580a25135382b99e8d3e34fb858bba311348",
                },
                -- Upstream publishes no aarch64 build of 1.35.0: this index
                -- builds it (defconfig, static, musl; tools/res/build.sh) from
                -- busybox-1.35.0.tar.bz2 -- a bare ELF too.
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/busybox/releases/download/1.35.0/busybox-1.35.0-linux-aarch64",
                        CN     = "https://gitcode.com/xlings-res/busybox/releases/download/1.35.0/busybox-1.35.0-linux-aarch64",
                    },
                    sha256 = "5e219079f7326bf8baa2e912b623f692223b52c85d9367383c76a438d74c007e",
                },
            },
        },
        -- The shell and the commands that work on files, text, archives and processes as one image, for a system that
        -- starts images itself (tools/res/build.sh, `busybox-openkal`). What asks Linux's kernel for more (mounts,
        -- modules, interfaces, init) is not in it.
        openkal = {
            deps = { runner = "xim:okrun@>=0.10.0" },
            ["latest"] = { ref = "1.37.0" },
            ["1.37.0"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/busybox/releases/download/1.37.0/busybox-1.37.0-openkal.tar.gz",
                    CN     = "https://gitcode.com/xlings-res/busybox/releases/download/1.37.0/busybox-1.37.0-openkal.tar.gz",
                },
                sha256 = { x86_64 = "fe72749e7c6a005c0b1a999a1dd652ee7dc8e8a4967ec7385493e4613c00d773", aarch64 = "fe72749e7c6a005c0b1a999a1dd652ee7dc8e8a4967ec7385493e4613c00d773" },
            },
        },
        macosx  = { inherits = "openkal", deps = {"xim:okrun@>=0.10.0"} },
        windows = { inherits = "openkal", deps = {"xim:okrun@>=0.10.0"} },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.path")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.libxpkg.log")

-- Linux has its own; every other platform reads the image's table, and a client before 2027.1.2.1 calls it the system's.
local function is_image() return pkginfo.platform() ~= "linux" end

-- The image's payload is its archive's directory. Where the system starts images itself a root is made from bin/, as
-- below; elsewhere a runner starts the program, by the one name that is registered.
local function install_image()
    fs.remove(pkginfo.install_dir())
    fs.move((pkginfo.install_file():gsub("%.tar%.gz$", "")), pkginfo.install_dir())
    -- A client before 2027.1.2.1 does not say which system it is on, and runs on none that starts images.
    if not system.platform or system.platform() ~= "openkal" then return true end
    local bindir = path.join(pkginfo.install_dir(), "bin")
    for applet in fs.read(path.join(pkginfo.install_dir(), "share", "busybox", "applets")):gmatch("[^\r\n]+") do
        if applet ~= "busybox" then fs.symlink("busybox", path.join(bindir, applet)) end
    end
    return fs.is_file(path.join(bindir, "sh"))
end

function install()
    if is_image() then return install_image() end
    -- The download is a bare ELF (no archive), the payload's bin/busybox.
    local bindir = path.join(pkginfo.install_dir(), "bin")
    local target = path.join(bindir, "busybox")
    fs.remove(pkginfo.install_dir())
    fs.mkdir(bindir)
    fs.copy(pkginfo.install_file(), target)
    fs.chmod(target, "755")
    -- One relative link per applet beside the binary (bin/sh -> busybox).
    -- Only `busybox` is registered, so a home's PATH gains nothing; a ROOT
    -- made from this payload (xlings subos new --rootfs) puts a package's
    -- bin/ into its /usr/bin, and gets sh, ls, init, mount... the way a
    -- distribution would. No shell takes part: on a system without one this
    -- payload is what the hooks of every other recipe get their shell from.
    for applet in system.exec({ target, "--list" }, { capture = true }):gmatch("[^\r\n]+") do
        if applet ~= "busybox" then fs.symlink("busybox", path.join(bindir, applet)) end
    end
    return fs.is_file(path.join(bindir, "sh"))
end

function config()
    if is_image() then
        xvm.add("busybox", { file = "bin/busybox", format = "ok" })
        return true
    end
    xvm.add("busybox", {
        bindir = path.join(pkginfo.install_dir(), "bin"),
    })
    log.info("busybox installed. Use `busybox <applet>` (e.g. `busybox ls -la`)")
    log.info("or `busybox --install -s <dir>` to populate per-applet symlinks.")
    return true
end

function uninstall()
    xvm.remove("busybox")
    return true
end
