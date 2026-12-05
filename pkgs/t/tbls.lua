-- tbls - CI-friendly database documentation and schema analysis tool.
--
-- Verified 2026-12-02 against k1LoW/tbls v1.97.0.  The official
-- release archives are flat (tbls plus CHANGELOG.md, CREDITS, LICENSE, and
-- README.md): Linux uses tar.gz, while macOS and Windows use zip.  SHA256
-- values below match the upstream checksums-{linux,darwin,windows}.txt files.
-- Windows ARM64 is omitted because upstream publishes no Windows ARM64 asset.

package = {
    spec = "2",

    name = "tbls",
    description = "CI-friendly tool for documenting and analyzing database schemas",
    homepage = "https://github.com/k1LoW/tbls",
    authors = {"k1LoW"},
    maintainers = {"k1LoW"},
    licenses = {"MIT"},
    repo = "https://github.com/k1LoW/tbls",
    docs = "https://github.com/k1LoW/tbls#readme",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"database", "documentation", "ci", "cli", "tools"},
    keywords = {"tbls", "database", "schema", "documentation", "sqlite", "sql"},

    programs = {"tbls"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/k1LoW/tbls/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/k1LoW/tbls/releases/download/${tag}/tbls_v${version}_linux_amd64.tar.gz",
                            aarch64 = "https://github.com/k1LoW/tbls/releases/download/${tag}/tbls_v${version}_linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/k1LoW/tbls/releases/download/${tag}/tbls_v${version}_darwin_amd64.zip",
                            aarch64 = "https://github.com/k1LoW/tbls/releases/download/${tag}/tbls_v${version}_darwin_arm64.zip",
                        },
                        windows = {
                            x86_64 = "https://github.com/k1LoW/tbls/releases/download/${tag}/tbls_v${version}_windows_amd64.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/k1LoW/tbls/releases/download/v${version}/tbls_v${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.97.0" },
            ["1.97.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "43c81f408495d9b626d0265a6ebb57c6d1c4a5e072d3eecc3e88825cc6c64e9a",
                    aarch64 = "5fcb86bd466980785c96b41b3d3cf968ec8f6ebeb715511bb7c0b1eb992c0c31",
                },
            },
        },
        macosx = {
            source = "https://github.com/k1LoW/tbls/releases/download/v${version}/tbls_v${version}_darwin_${arch_alias}.zip",
            ["latest"] = { ref = "1.97.0" },
            ["1.97.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "2850623e14a8cbef5557034dee11c24dbb4367dcaf0daf04d816bfcc57bda2d3",
                    aarch64 = "b070982d474e84421a2046f45ab67541a0a6df209b2253a7a8f5a6b4b80ad8b9",
                },
            },
        },
        windows = {
            source = "https://github.com/k1LoW/tbls/releases/download/v${version}/tbls_v${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "1.97.0" },
            ["1.97.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "7b7a270bf5517f0d436ce483d497374a6dc64a716e7ec9a30b2241facde0d02c",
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

local function expected_files(ext)
    return {
        "tbls" .. ext,
        "CHANGELOG.md",
        "CREDITS",
        "LICENSE",
        "README.md",
    }
end

local function is_windows_archive(path)
    return os.getenv("OS") == "Windows_NT"
        or tostring(path):lower():match("_windows_") ~= nil
end

local function is_zip(path)
    return tostring(path):lower():match("%.zip$") ~= nil
end

local function move_flat_files(parent, dir, files)
    for _, rel in ipairs(files) do
        local src = parent .. "/" .. rel
        if os.isfile(src) then
            os.mv(src, dir .. "/" .. rel)
        end
    end
end

function installed()
    return payload.present(expected_files(""))
        or payload.present(expected_files(".exe"))
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then
        error("tbls: install_file is empty")
    end

    local dir = pkginfo.install_dir()
    local normalized = archive:gsub("\\\\", "/")
    local parent = normalized:match("^(.*)/[^/]+$") or "."
    local is_win = is_windows_archive(normalized)
    local is_archive_zip = is_zip(normalized)
    local ext = is_win and ".exe" or ""
    local files = expected_files(ext)

    os.tryrm(dir)
    fs.mkdir_p(dir)

    if is_win then
        if os.isfile(archive) then
            -- Flat Windows zip: payload.unpack uses the system tar.exe, not a
            -- PATH-selected GNU tar that cannot read zip files.
            payload.unpack{}
        elseif os.isfile(parent .. "/tbls.exe") then
            move_flat_files(parent, dir, files)
        else
            error("tbls: neither archive (" .. archive .. ") nor extracted binary exists")
        end
    elseif os.isfile(archive) then
        -- Linux tarballs and macOS zips are flat; extract into this payload.
        local command = is_archive_zip and 'tar -xf "%s" -C "%s"'
            or 'tar -xzf "%s" -C "%s"'
        system.exec(string.format(command, normalized, dir))
    elseif os.isfile(parent .. "/tbls") then
        move_flat_files(parent, dir, files)
    else
        error("tbls: neither archive (" .. archive .. ") nor extracted binary exists")
    end

    local binary = dir .. "/tbls" .. ext
    if not is_win and os.isfile(binary) then
        system.exec(string.format([[chmod +x "%s"]], binary))
    end
    payload.require(files)
    return true
end

function config()
    xvm.add("tbls", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("tbls")
    return true
end
