-- fastfetch - A maintained, feature-rich and performance oriented, neofetch like system information tool.
--
-- Platform and architecture coverage (verified against fastfetch-cli/fastfetch 2.71.0):
--   linux    x86_64, aarch64   fastfetch-linux-{amd64,aarch64}.tar.gz
--     (dynamic ELF; DT_NEEDED: libm.so.6, libc.so.6[, ld-linux-aarch64.so.1]; max GLIBC_2.34)
--   macosx   x86_64, aarch64   fastfetch-macos-universal.tar.gz
--   windows  x86_64            fastfetch-windows-amd64.zip

package = {
    spec = "2",

    name = "fastfetch",
    description = "A maintained, feature-rich and performance oriented, neofetch like system information tool",
    homepage = "https://github.com/fastfetch-cli/fastfetch",
    authors = {"Linus Dierheimer"},
    maintainers = {"https://github.com/fastfetch-cli/fastfetch/graphs/contributors"},
    licenses = {"MIT"},
    repo = "https://github.com/fastfetch-cli/fastfetch",
    docs = "https://github.com/fastfetch-cli/fastfetch/wiki",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "system", "tools"},
    keywords = {"fastfetch", "neofetch", "sysinfo", "system-info", "cli"},

    programs = {"fastfetch", "flashfetch"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/fastfetch-cli/fastfetch/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/fastfetch-cli/fastfetch/releases/download/${tag}/fastfetch-linux-amd64.tar.gz",
                            aarch64 = "https://github.com/fastfetch-cli/fastfetch/releases/download/${tag}/fastfetch-linux-aarch64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/fastfetch-cli/fastfetch/releases/download/${tag}/fastfetch-macos-universal.tar.gz",
                            aarch64 = "https://github.com/fastfetch-cli/fastfetch/releases/download/${tag}/fastfetch-macos-universal.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/fastfetch-cli/fastfetch/releases/download/${tag}/fastfetch-windows-amd64.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            deps = {
                runtime = { "xim:glibc@>=2.39" },
            },
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/fastfetch
                GLOBAL = "https://github.com/fastfetch-cli/fastfetch/releases/download/${version}/fastfetch-linux-${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/fastfetch/releases/download/${version}/fastfetch-linux-${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "2.72.0" },
            ["2.71.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "aarch64" },
                sha256 = {
                    x86_64 = "abf5c99a3702cce8d3c7fa2cccd3ac205076ae0f2e45bced24a42a68821702d6",
                    aarch64 = "458248f2b3abab9c5e0a5b9df12cdcd1a966b355ddd5f3244a5eb47d17d33412",
                },
                -- floor: before this the shim pointed at no program and every run failed.
                revision = 2,
                floor = 2,
            },
            ["2.72.0"] = {
                arch_alias = {
                    x86_64 = "amd64",
                    aarch64 = "aarch64",
                },
                sha256 = {
                    x86_64 = "bb18afe171c65e12fed88ee0f5e5b26031412d6b9c21d6d65d6ebee15ef8e083",
                    aarch64 = "18302635aea6e4cd91a6d82cda4da8f740c54daea37699a275dce5ccff952dd4",
                },
            },
        },
        macosx = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/fastfetch
                GLOBAL = "https://github.com/fastfetch-cli/fastfetch/releases/download/${version}/fastfetch-macos-universal.tar.gz",
                CN = "https://gitcode.com/xlings-res/fastfetch/releases/download/${version}/fastfetch-macos-universal.tar.gz",
            },
            ["latest"] = { ref = "2.72.0" },
            ["2.71.0"] = {
                sha256 = {
                    x86_64 = "6e503980ac268b072259f00e5c439eb90a420535f3593704c096b5b3bea64199",
                    aarch64 = "6e503980ac268b072259f00e5c439eb90a420535f3593704c096b5b3bea64199",
                },
                -- floor: before this the shim pointed at no program and every run failed.
                revision = 2,
                floor = 2,
            },
            ["2.72.0"] = {
                url = "https://github.com/fastfetch-cli/fastfetch/releases/download/2.72.0/fastfetch-macos-universal.tar.gz",
                sha256 = {
                    x86_64 = "6da1b4fc3bc6276f962cd2d10ff237e1ddc2d356a5da8908db8208e330faa415",
                    aarch64 = "6da1b4fc3bc6276f962cd2d10ff237e1ddc2d356a5da8908db8208e330faa415",
                },
            },
        },
        windows = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/fastfetch
                GLOBAL = "https://github.com/fastfetch-cli/fastfetch/releases/download/${version}/fastfetch-windows-amd64.zip",
                CN = "https://gitcode.com/xlings-res/fastfetch/releases/download/${version}/fastfetch-windows-amd64.zip",
            },
            ["latest"] = { ref = "2.72.0" },
            ["2.71.0"] = {
                sha256 = {
                    x86_64 = "58eeee82c52120e981891826be1c5810788bc0083b13d870684bbc85b03628e9",
                },
                revision = 2,
            },
            ["2.72.0"] = {
                url = "https://github.com/fastfetch-cli/fastfetch/releases/download/2.72.0/fastfetch-windows-amd64.zip",
                sha256 = {
                    x86_64 = "97f71d460f514acb8405aa861e7a957b8378d79f91ce17adfb1193e32a6b4038",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")

-- Where the programs are. The Linux and macOS archives carry one top directory
-- (fastfetch-linux-amd64/, fastfetch-macos-universal/) whose usr/bin holds
-- them, and install() places what was extracted as it is, so on those the
-- payload root is that directory, not the install directory; the Windows zip
-- has fastfetch.exe at its root. The root is found, not assumed: config()
-- pointed the shim at <install_dir>/usr/bin, which does not exist, and every
-- run said "executable 'fastfetch' not found".
local function _root()
    local dir = pkginfo.install_dir()
    if os.isfile(dir .. "/fastfetch.exe") or os.isfile(dir .. "/usr/bin/fastfetch") then
        return dir
    end
    for _, d in ipairs(os.dirs(dir .. "/*")) do
        if os.isfile(d .. "/usr/bin/fastfetch") then
            return d
        end
    end
    return dir
end

local function _bindir()
    local root = _root()
    if os.isfile(root .. "/fastfetch.exe") then
        return root
    end
    return root .. "/usr/bin"
end

function installed()
    local root = _root()
    return os.isfile(root .. "/usr/bin/fastfetch") or os.isfile(root .. "/fastfetch.exe")
end

function install()
    local src = pkginfo.install_file()
    local dir = pkginfo.install_dir()

    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(src .. "/*", dir)
    return true
end

function config()
    local bindir = _bindir()
    xvm.add("fastfetch", { bindir = bindir })
    xvm.add("flashfetch", { bindir = bindir })
    return true
end

function uninstall()
    xvm.remove("fastfetch")
    xvm.remove("flashfetch")
    os.tryrm(pkginfo.install_dir())
    return true
end
