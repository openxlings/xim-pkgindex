-- Air: live reload for Go applications (air-verse/air).
-- Verified v1.67.4 archives: flat air[.exe], LICENSE and four README files.
-- Linux binaries are static ELF; macOS links only system libraries; Windows
-- imports only kernel32.dll. Both amd64 and arm64 archives were inspected.
-- Checksums match the upstream checksum manifest and GitHub asset digests.
-- Air itself needs no Go runtime. Building a user's Go project requires the
-- user's Go SDK (and the project's dependencies); this package does not install it.

package = {
    spec = "2",
    name = "air",
    description = "Live reload for Go applications",
    homepage = "https://github.com/air-verse/air",
    authors = {"Air contributors"},
    licenses = {"GPL-3.0"},
    repo = "https://github.com/air-verse/air",
    docs = "https://github.com/air-verse/air#readme",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"development", "tools"},
    keywords = {"air", "go", "golang", "live-reload", "watch"},
    programs = {"air"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/air-verse/air/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/air-verse/air/releases/download/${tag}/air_${version}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/air-verse/air/releases/download/${tag}/air_${version}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/air-verse/air/releases/download/${tag}/air_${version}_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/air-verse/air/releases/download/${tag}/air_${version}_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/air-verse/air/releases/download/${tag}/air_${version}_windows_amd64.tar.gz",
                        aarch64 = "https://github.com/air-verse/air/releases/download/${tag}/air_${version}_windows_arm64.tar.gz",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/air
                GLOBAL = "https://github.com/air-verse/air/releases/download/v${version}/air_${version}_linux_${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/air/releases/download/${version}/air_${version}_linux_${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "1.67.4" },
            ["1.67.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "c8cc405210e557e2681275688ce700441eac53db9fb42bb58764874ee9aa783d",
                    aarch64 = "3b138e3cc01c6f1f077f555baa1db45215c02f1aa57db8ab0b5b082a76a45743",
                },
                revision = 1,
            },
        },
        macosx = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/air
                GLOBAL = "https://github.com/air-verse/air/releases/download/v${version}/air_${version}_darwin_${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/air/releases/download/${version}/air_${version}_darwin_${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "1.67.4" },
            ["1.67.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "a6eccc0afea79497d74edb2f0fc603fd518ac9825a83e487d9e419ee5786035c",
                    aarch64 = "377e3f6ad87dc27a1fe665a78229c619188cf70d05ddc24d62ba065ee0824934",
                },
                revision = 1,
            },
        },
        windows = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/air
                GLOBAL = "https://github.com/air-verse/air/releases/download/v${version}/air_${version}_windows_${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/air/releases/download/${version}/air_${version}_windows_${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "1.67.4" },
            ["1.67.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "c35dbd568cff98055cc382d003bfda06bcdae82389568fb5e60ce5da278fa79d",
                    aarch64 = "112652a568f645486c6701db7a99c81cf404b4d4b066826903b02642c926e8a2",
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
import("xim.pkgindex.shell")
import("xim.pkgindex.winpath")

local function is_windows()
    return os.getenv("OS") == "Windows_NT"
        or pkginfo.install_dir():match("^[A-Za-z]:") ~= nil
end

local function required_files()
    return {
        is_windows() and "air.exe" or "air",
        "LICENSE", "README.md", "README-ja.md", "README-zh_cn.md", "README-zh_tw.md",
    }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then error("air: install_file is empty") end
    local dir = pkginfo.install_dir()
    local files = required_files()
    os.tryrm(dir)
    fs.mkdir_p(dir)

    -- Flat archives must not drag other packages' files from the shared cache.
    if os.isfile(archive) then
        if is_windows() then
            local root = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
            -- exec-quoting-ok: use System32 tar, not an MSYS tar with drive-letter parsing.
            system.exec(root .. "\\System32\\tar.exe -xzf " .. shell.quote(winpath.native(archive))
                .. " -C " .. shell.quote(winpath.native(dir)))
        else
            shell.exec({"tar", "-xzf", archive, "-C", dir})
        end
    else
        -- Some clients remove the archive after extracting it beside install_file.
        local parent = archive:gsub("\\", "/"):match("^(.*)/[^/]+$") or "."
        for _, file in ipairs(files) do
            if not os.isfile(parent .. "/" .. file) then
                error("air: missing extracted file " .. parent .. "/" .. file)
            end
            os.mv(parent .. "/" .. file, dir .. "/" .. file)
        end
    end
    if not is_windows() then shell.exec({"chmod", "+x", dir .. "/air"}) end
    payload.require(files)
    return true
end

function config()
    xvm.add("air", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("air")
    return true
end
