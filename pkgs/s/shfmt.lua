-- shfmt — a shell parser, formatter, and interpreter with bash, POSIX, mksh,
-- and zsh support (mvdan/sh).
--
-- Distribution: upstream publishes raw single-file binaries built with
-- `CGO_ENABLED=0 go build -trimpath -ldflags="-w -s"` (per v3.14.1 release notes).
-- Because the filename is not a recognized archive format, xlings downloads
-- the raw binary directly into runtimedir without extracting; `install()` moves
-- `pkginfo.install_file()` to `<install_dir>/shfmt` (or `shfmt.exe` on Windows)
-- and marks it executable on Unix.
--
-- Verified against mvdan/sh release v3.14.1 (SHA-256 matched GitHub release digests):
--   linux/x86_64    shfmt_v3.14.1_linux_amd64    (ELF64 static, readelf -d: no dynamic section, ldd: not dynamic)
--   linux/aarch64   shfmt_v3.14.1_linux_arm64    (ELF64 static, readelf -d: no dynamic section)
--   macosx/x86_64   shfmt_v3.14.1_darwin_amd64   (Mach-O 64-bit x86_64)
--   macosx/aarch64  shfmt_v3.14.1_darwin_arm64   (Mach-O 64-bit arm64)
--   windows/x86_64  shfmt_v3.14.1_windows_amd64.exe (PE32+ console, imports kernel32.dll only)
-- Upstream v3.14.1 publishes no windows/arm64 binary, so windows covers x86_64 only.

package = {
    spec = "3",

    name = "shfmt",
    description = "A shell formatter, parser, and interpreter with bash, POSIX, and zsh support",
    homepage = "https://github.com/mvdan/sh",
    maintainers = {"mvdan"},
    licenses = {"BSD-3-Clause"},
    repo = "https://github.com/mvdan/sh",
    docs = "https://pkg.go.dev/mvdan.cc/sh/v3",


    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "shell", "formatter", "tools"},
    keywords = {"shfmt", "shell", "bash", "posix", "zsh", "formatter", "linter"},

    programs = {"shfmt"},
    xvm_enable = true,

    -- Verified upstream release assets; no CN mirror has been verified.
    extensions = {
        autoupdate = {
            source = "https://github.com/mvdan/sh/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/mvdan/sh/releases/download/${tag}/shfmt_v${version}_linux_amd64",
                            aarch64 = "https://github.com/mvdan/sh/releases/download/${tag}/shfmt_v${version}_linux_arm64",
                        },
                        macosx = {
                            x86_64 = "https://github.com/mvdan/sh/releases/download/${tag}/shfmt_v${version}_darwin_amd64",
                            aarch64 = "https://github.com/mvdan/sh/releases/download/${tag}/shfmt_v${version}_darwin_arm64",
                        },
                        windows = {
                            x86_64 = "https://github.com/mvdan/sh/releases/download/${tag}/shfmt_v${version}_windows_amd64.exe",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/shfmt
                GLOBAL = "https://github.com/mvdan/sh/releases/download/v${version}/shfmt_v${version}_linux_${arch_alias}",
                CN = "https://gitcode.com/xlings-res/shfmt/releases/download/${version}/shfmt_v${version}_linux_${arch_alias}",
            },
            ["latest"] = { ref = "3.15.0" },
            ["3.14.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "76e77641faa025814b77f153b29796b8e6fa2fca03e0c76a691608b86c7ea7bf",
                    aarch64 = "5f2db09dae91fca848f7adbdd014632e921a383863a2ad7e0450ad3aba0c6489",
                },
                revision = 1,
            },
            ["3.15.0"] = {
                arch_alias = {
                    x86_64 = "amd64",
                    aarch64 = "arm64",
                },
                sha256 = {
                    x86_64 = "f2492d84c0608cccadabf7b1f94f0b669352f17c5d19ecac5f1418b6835f5e41",
                    aarch64 = "80d76b688845a088c186a33842ab92678de473535e8c4a52a8777d0c69bd435a",
                },
            },
        },
        macosx = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/shfmt
                GLOBAL = "https://github.com/mvdan/sh/releases/download/v${version}/shfmt_v${version}_darwin_${arch_alias}",
                CN = "https://gitcode.com/xlings-res/shfmt/releases/download/${version}/shfmt_v${version}_darwin_${arch_alias}",
            },
            ["latest"] = { ref = "3.15.0" },
            ["3.14.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "d33eee0da0f92835b3562e9767a05cee7e4eaeef47daa03bfd09da17b4b590a6",
                    aarch64 = "b7c872db63553ccffc7253aba3ed7d4885a27d83f1ba567b1138c6315a5847e5",
                },
                revision = 1,
            },
            ["3.15.0"] = {
                arch_alias = {
                    x86_64 = "amd64",
                    aarch64 = "arm64",
                },
                sha256 = {
                    x86_64 = "443074cbeda9421d3733e33f2600f918f92a0e3386dfd012379a7c933f06e89d",
                    aarch64 = "f47c095e05b61181986ae2043ff5025b6b7232ac194a75f519ab3f8e364653a9",
                },
            },
        },
        windows = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/shfmt
                GLOBAL = "https://github.com/mvdan/sh/releases/download/v${version}/shfmt_v${version}_windows_${arch_alias}.exe",
                CN = "https://gitcode.com/xlings-res/shfmt/releases/download/${version}/shfmt_v${version}_windows_${arch_alias}.exe",
            },
            ["latest"] = { ref = "3.15.0" },
            ["3.14.1"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "13629ce28442ca80b6b5a819f7574ab39e1c28c6e26734ca816c9714e04851df",
                },
                revision = 1,
            },
            ["3.15.0"] = {
                arch_alias = {
                    x86_64 = "amd64",
                },
                sha256 = {
                    x86_64 = "78a8d36b2e43fb791f47e34a8185f0252da0111dba89f86bc66482d0815859a5",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.path")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")

-- The download is the program, placed in install_dir under the upstream's
-- name (shfmt_v<version>_<os>_<arch>[.exe]); install() names it shfmt.
local function _exe()
    return path.join(pkginfo.install_dir(), pkginfo.platform() == "windows" and "shfmt.exe" or "shfmt")
end

function installed()
    return fs.is_file(_exe())
end

function install()
    local landed = path.join(pkginfo.install_dir(), path.filename(pkginfo.install_file()))
    fs.move(landed, _exe())
    fs.chmod(_exe(), "+x")
end

function config()
    xvm.add("shfmt", { bindir = pkginfo.install_dir() })
end

function uninstall()
    xvm.remove("shfmt")
end
