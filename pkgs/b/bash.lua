package = {
    spec = "1",

    homepage = "https://www.gnu.org/software/bash/",
    name = "bash",
    description = "GNU Bash, the Bourne Again SHell",

    authors = {"Chet Ramey", "Free Software Foundation"},
    licenses = {"GPL-3.0-or-later"},
    repo = "https://git.savannah.gnu.org/cgit/bash.git",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"shell", "system"},
    keywords = {"bash", "shell", "sh", "gnu"},

    programs = {"bash"},
    xvm_enable = true,

    -- Built from upstream 5.2.37 against xim:glibc 2.44.3 with xim:gcc 16.1.0
    -- (CFLAGS -O2 -std=gnu17: bash 5.2 predates C23's prototypes), no curses
    -- (bash's own termcap). Its only NEEDED is libc.so.6, so the installer's
    -- elfpatch is the whole relocation. A SubOS root (`subos new --rootfs`,
    -- luban-core) puts its bin/ into /usr/bin.
    extensions = {
        autoupdate = {
            divergence = "platform",
            source = "https://github.com/xlings-res/bash/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/xlings-res/bash/releases/download/${version}/bash-${version}-linux-x86_64.tar.gz",
                            aarch64 = "https://github.com/xlings-res/bash/releases/download/${version}/bash-${version}-linux-aarch64.tar.gz",
                        },
                        macosx = {
                            aarch64 = "https://github.com/xlings-res/bash/releases/download/${version}/bash-${version}-macosx-arm64.tar.gz",
                        },
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            x86_64 = "https://gitcode.com/xlings-res/bash/releases/download/${version}/bash-${version}-linux-x86_64.tar.gz",
                            aarch64 = "https://gitcode.com/xlings-res/bash/releases/download/${version}/bash-${version}-linux-aarch64.tar.gz",
                        },
                        macosx = {
                            aarch64 = "https://gitcode.com/xlings-res/bash/releases/download/${version}/bash-${version}-macosx-arm64.tar.gz",
                        },
                    },
                    required = true,
                },
            },
            verify = "sha256-sidecar",
        },
    },

    xpm = {
        linux = {
            deps = { "xim:glibc" },
            ["latest"] = { ref = "5.2.37" },
            ["5.2.37"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "4e2f4be7fd46b747d321310c655eb65ba5493ed442ab7df2c6af8801478940c9",
                    aarch64 = "05329d7866f3b7d8bfed907f237b495cdf704cea64e5e0670045bc3cc481bd9a",
                },
            },
        },
        -- Built by tools/res/native/macos-tools.py for macOS 14 and later: it links the system's libraries alone.
        macosx = {
            ["latest"] = { ref = "5.2.37" },
            ["5.2.37"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/bash/releases/download/5.2.37/bash-5.2.37-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/bash/releases/download/5.2.37/bash-5.2.37-macosx-arm64.tar.gz",
                    },
                    sha256 = "7d5a4cabb75fe298435e9d8f413dfb12daaabf8b27199b3d291400947aa5ac7d",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")

function install()
    local dir = pkginfo.install_dir()
    local staged = path.join(dir, "bin", "bash")
    if not os.isfile(staged) then
        local payload = "bash-" .. pkginfo.version()
        if os.isdir(payload) then
            os.tryrm(dir)
            os.mv(payload, dir)
        end
    end
    return os.isfile(staged)
end

function config()
    xvm.add("bash", { bindir = path.join(pkginfo.install_dir(), "bin") })
    return true
end

function uninstall()
    xvm.remove("bash")
    return true
end
