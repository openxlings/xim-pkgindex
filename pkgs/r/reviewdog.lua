-- Official v0.21.3 assets are flat tar.gz archives on every platform,
-- including Windows. SHA256 values match upstream checksums.txt and release
-- digests; Linux binaries are statically linked Go executables.
package = {
    spec = "2",
    name = "reviewdog",
    description = "Report linter diagnostics locally or as code review comments",
    homepage = "https://reviewdog.dev",
    authors = {"reviewdog contributors"},
    maintainers = {"reviewdog"},
    licenses = {"MIT"},
    repo = "https://github.com/reviewdog/reviewdog",
    docs = "https://github.com/reviewdog/reviewdog#usage",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "development", "tools"},
    keywords = {"reviewdog", "lint", "review", "diagnostics"},
    programs = {"reviewdog"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/reviewdog/reviewdog/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/reviewdog/reviewdog/releases/download/${tag}/reviewdog_${version}_Linux_x86_64.tar.gz",
                            aarch64 = "https://github.com/reviewdog/reviewdog/releases/download/${tag}/reviewdog_${version}_Linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/reviewdog/reviewdog/releases/download/${tag}/reviewdog_${version}_Darwin_x86_64.tar.gz",
                            aarch64 = "https://github.com/reviewdog/reviewdog/releases/download/${tag}/reviewdog_${version}_Darwin_arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/reviewdog/reviewdog/releases/download/${tag}/reviewdog_${version}_Windows_x86_64.tar.gz",
                            aarch64 = "https://github.com/reviewdog/reviewdog/releases/download/${tag}/reviewdog_${version}_Windows_arm64.tar.gz",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/reviewdog
                GLOBAL = "https://github.com/reviewdog/reviewdog/releases/download/v${version}/reviewdog_${version}_Linux_${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/reviewdog/releases/download/${version}/reviewdog_${version}_Linux_${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "0.21.3" },
            ["0.21.3"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "7029c2faf54e1237454cae8f1adf876c965b3d13d054f1a392206459091af4a1",
                    aarch64 = "bf84e546444cbb0325f1f2c6151549c79673117573b737884ba8ecbe9d04dc85",
                },
                revision = 1,
            },
        },
        macosx = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/reviewdog
                GLOBAL = "https://github.com/reviewdog/reviewdog/releases/download/v${version}/reviewdog_${version}_Darwin_${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/reviewdog/releases/download/${version}/reviewdog_${version}_Darwin_${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "0.21.3" },
            ["0.21.3"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "ca114007f4562062b4b54b422d8d2d21317b548ec64b7848e7e2aea52e490abd",
                    aarch64 = "c2a393e438e1d6dfe64e4a5ee103f1f1e839fff605f26686d6a7083770cd0afd",
                },
                revision = 1,
            },
        },
        windows = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/reviewdog
                GLOBAL = "https://github.com/reviewdog/reviewdog/releases/download/v${version}/reviewdog_${version}_Windows_${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/reviewdog/releases/download/${version}/reviewdog_${version}_Windows_${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "0.21.3" },
            ["0.21.3"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "055ef6db0cbe744a118fc67e6f5927cbe1f2e7b4d60ab2a68934d8492ff1569a",
                    aarch64 = "837f7fd4401283901d660c127c4bf802e16d7f68304c88490828defaf9bb2390",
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
import("xim.pkgindex.winpath")

local function required_files(ext)
    return { "reviewdog" .. ext, "LICENSE", "README.md" }
end

function installed()
    return payload.present(required_files("")) or payload.present(required_files(".exe"))
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    local normalized = archive:gsub("\\", "/")
    local parent = normalized:match("^(.*)/[^/]+$") or "."
    local windows = normalized:match("_Windows_") ~= nil or os.getenv("OS") == "Windows_NT"
    local ext = windows and ".exe" or ""
    os.tryrm(dir)
    fs.mkdir_p(dir)
    if os.isfile(archive) then
        -- The shared unpack helper's Windows fallback only handles zip.
        if windows then
            local sysroot = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
            local systar = sysroot .. "\\System32\\tar.exe"
            -- exec-quoting-ok: cmd.exe must see the system tar executable as its first token
            system.exec(string.format('%s -xf "%s" -C "%s"', systar, winpath.native(archive), winpath.native(dir)))
        else
            system.exec(string.format('tar -xf "%s" -C "%s"', archive, dir))
        end
    elseif os.isfile(parent .. "/reviewdog" .. ext) then
        for _, file in ipairs(required_files(ext)) do
            os.mv(parent .. "/" .. file, dir .. "/" .. file)
        end
    else
        error("reviewdog: archive not found at " .. archive)
    end
    if not windows then
        system.exec(string.format('chmod +x "%s/reviewdog"', dir))
    end
    return payload.require(required_files(ext))
end

function config()
    xvm.add("reviewdog", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("reviewdog")
    return true
end
