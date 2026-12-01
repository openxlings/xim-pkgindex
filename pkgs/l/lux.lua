-- Lux: official v0.24.1 archives contain only lux (POSIX) or lux.exe (Windows).
-- All six SHA256 values were checked against lux_0.24.1_checksums.txt and
-- downloaded upstream assets. FFmpeg is optional for merging media; this
-- package does not install it, fetch videos, or change system configuration.
package = {
    spec = "2",
    name = "lux",
    description = "Fast and simple command-line video downloader",
    homepage = "https://github.com/iawia002/lux",
    authors = {"iawia002"},
    maintainers = {"https://github.com/iawia002/lux/graphs/contributors"},
    licenses = {"MIT"},
    repo = "https://github.com/iawia002/lux",
    docs = "https://github.com/iawia002/lux#readme",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "cli", "media"},
    keywords = {"lux", "video", "downloader", "media"},
    programs = {"lux"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/iawia002/lux/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/iawia002/lux/releases/download/${tag}/lux_${version}_Linux_x86_64.tar.gz",
                            aarch64 = "https://github.com/iawia002/lux/releases/download/${tag}/lux_${version}_Linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/iawia002/lux/releases/download/${tag}/lux_${version}_Darwin_x86_64.tar.gz",
                            aarch64 = "https://github.com/iawia002/lux/releases/download/${tag}/lux_${version}_Darwin_arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/iawia002/lux/releases/download/${tag}/lux_${version}_Windows_x86_64.zip",
                            aarch64 = "https://github.com/iawia002/lux/releases/download/${tag}/lux_${version}_Windows_arm64.zip",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/lux
                GLOBAL = "https://github.com/iawia002/lux/releases/download/v${version}/lux_${version}_Linux_${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/lux/releases/download/${version}/lux_${version}_Linux_${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "0.24.1" },
            ["0.24.1"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "9cb35bb2d6414be130e91e25962bbfdaa1905ddeba40467aa552ad2e04372ee4",
                    aarch64 = "479b09290b8ddda43c994ec5685649eb4635f4bd24ff24e494eddaae473879d7",
                },
                revision = 1,
            },
        },
        macosx = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/lux
                GLOBAL = "https://github.com/iawia002/lux/releases/download/v${version}/lux_${version}_Darwin_${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/lux/releases/download/${version}/lux_${version}_Darwin_${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "0.24.1" },
            ["0.24.1"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "fdaae939f0f9196626f76bfa4a8e1c7ff5592d2c5b206ddae8d849c09c720614",
                    aarch64 = "550433a17a3f4c18329be525828c4707fab4de8f5d4b8a1a711c189fd0798e2f",
                },
                revision = 1,
            },
        },
        windows = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/lux
                GLOBAL = "https://github.com/iawia002/lux/releases/download/v${version}/lux_${version}_Windows_${arch_alias}.zip",
                CN = "https://gitcode.com/xlings-res/lux/releases/download/${version}/lux_${version}_Windows_${arch_alias}.zip",
            },
            ["latest"] = { ref = "0.24.1" },
            ["0.24.1"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "bc487da29bac7c0d76607b8ebbe5ca43d6d94c927e551165344eeae713b02098",
                    aarch64 = "8920adababa3d76448a1fd4a2cbfd45d148a738c5ed1682c015d800e28e0787f",
                },
                revision = 1,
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
    return payload.present({ "lux" }) or payload.present({ "lux.exe" })
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then error("lux: install_file is empty") end
    local normalized = archive:gsub("\\", "/")
    local parent = normalized:match("^(.*)/[^/]+$") or "."
    local is_win = normalized:match("%.zip$") ~= nil
    local exe = is_win and "lux.exe" or "lux"
    local dir = pkginfo.install_dir()

    os.tryrm(dir)
    fs.mkdir_p(dir)
    -- Flat archives must not move the whole shared download directory.
    if os.isfile(archive) then
        if is_win then
            payload.unpack{}
        else
            system.exec(string.format([[tar -xzf "%s" -C "%s"]], normalized, dir))
        end
    elseif os.isfile(parent .. "/" .. exe) then
        os.mv(parent .. "/" .. exe, dir .. "/" .. exe)
    else
        error("lux: neither archive nor extracted " .. exe .. " exists beside " .. archive)
    end
    if not is_win and os.isfile(dir .. "/" .. exe) then
        system.exec(string.format([[chmod +x "%s"]], dir .. "/" .. exe))
    end
    payload.require({ exe })
    return true
end

function config()
    xvm.add("lux", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("lux")
    return true
end
