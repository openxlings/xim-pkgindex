-- Vector is a CLI observability pipeline. Its release archives include service
-- units and example configuration; install only bin/vector (or vector.exe).
-- SHA256 values match the v0.63.0 upstream SHA256SUMS and matching GitHub asset
-- digests. Only verified release assets are listed; no updater is configured.
package = {
    spec = "2",
    name = "vector",
    description = "High-performance observability data pipeline CLI",
    homepage = "https://vector.dev",
    authors = {"Datadog"},
    maintainers = {"https://github.com/vectordotdev/vector/graphs/contributors"},
    licenses = {"MPL-2.0"},
    repo = "https://github.com/vectordotdev/vector",
    docs = "https://vector.dev/docs/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"observability", "cli", "tools"},
    keywords = {"vector", "observability", "logs", "metrics", "traces", "pipeline"},
    programs = {"vector"},
    xvm_enable = true,

    xpm = {
        linux = {
            source = "https://github.com/vectordotdev/vector/releases/download/v${version}/vector-${version}-${arch_alias}-unknown-linux-gnu.tar.gz",
            ["latest"] = { ref = "0.63.0" },
            ["0.63.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "aarch64" },
                sha256 = {
                    x86_64 = "f55cdc13e8e1f6930ba7e812d7791e0aa443a4caf7e5d830eec4051030d4a52c",
                    aarch64 = "c7f0139eda43604fa2d0beea811c00c48818615747d1ab55720f1be13101fabf",
                },
            },
        },
        macosx = {
            source = "https://github.com/vectordotdev/vector/releases/download/v${version}/vector-${version}-${arch_alias}-apple-darwin.tar.gz",
            ["latest"] = { ref = "0.63.0" },
            ["0.63.0"] = {
                arch_alias = { aarch64 = "arm64" },
                sha256 = {
                    aarch64 = "9ee68426941755b74c5033fdad27e87484d0c4da607c5f41b379660fa2e9db1f",
                },
            },
        },
        windows = {
            source = "https://github.com/vectordotdev/vector/releases/download/v${version}/vector-${version}-${arch_alias}-pc-windows-msvc.zip",
            ["latest"] = { ref = "0.63.0" },
            ["0.63.0"] = {
                arch_alias = { x86_64 = "x86_64" },
                sha256 = {
                    x86_64 = "f424d0f40a951020b962e6a401775c16ebef79a97f5516e96d63ab122c8857d4",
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
import("xim.pkgindex.shell")
import("xim.pkgindex.winpath")

local function archive_info(archive)
    local normalized = archive:gsub("\\", "/")
    local filename = normalized:match("([^/]+)$") or normalized
    local prefix = "vector-" .. tostring(pkginfo.version()) .. "-"
    if filename:sub(1, #prefix) ~= prefix then
        error("vector: unexpected release archive " .. filename)
    end

    local suffix = filename:sub(#prefix + 1)
    local is_windows = suffix:match("%.zip$") ~= nil
    if is_windows then
        suffix = suffix:gsub("%.zip$", "")
    else
        suffix = suffix:gsub("%.tar%.gz$", "")
        if suffix == filename:sub(#prefix + 1) then
            error("vector: unsupported archive format " .. filename)
        end
    end
    if suffix == "" then error("vector: release archive has no target triple") end

    local executable = is_windows and "vector.exe" or "vector"
    local member = is_windows and ("bin/" .. executable) or ("vector-" .. suffix .. "/bin/" .. executable)
    return normalized, filename, member, executable, is_windows
end

function installed()
    return payload.present({"vector"}) or payload.present({"vector.exe"})
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then error("vector: install_file is empty") end

    local dir = pkginfo.install_dir()
    local normalized, filename, member, executable, is_windows = archive_info(archive)
    local parent = normalized:match("^(.*)/[^/]+$") or "."
    os.tryrm(dir)
    fs.mkdir_p(dir)

    if os.isfile(archive) then
        if is_windows then
            local system_root = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
            local system_tar = system_root .. "\\System32\\tar.exe"
            -- exec-quoting-ok: the first token is the inbox tar.exe, which cmd.exe must see unquoted
            system.exec(string.format('%s -xf "%s" --strip-components=1 -C "%s" "%s"',
                system_tar, winpath.native(archive), winpath.native(dir), member))
        else
            shell.exec({"tar", "-xzf", normalized, "-C", dir, "--strip-components=3", "./" .. member})
            shell.exec({"chmod", "+x", dir .. "/" .. executable})
        end
    else
        -- xlings may already have extracted an archive beside install_file().
        local extracted = parent .. "/" .. member
        if not os.isfile(extracted) then
            error("vector: archive " .. filename .. " and extracted executable " .. extracted .. " are missing")
        end
        os.mv(extracted, dir .. "/" .. executable)
        if not is_windows then shell.exec({"chmod", "+x", dir .. "/" .. executable}) end
    end

    payload.require({executable})
    return true
end

function config()
    xvm.add("vector", {bindir = pkginfo.install_dir()})
    return true
end

function uninstall()
    xvm.remove("vector")
    return true
end
