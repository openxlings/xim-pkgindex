-- rpk: Redpanda's standalone command-line client (not the Redpanda server).
-- Release assets and SHA-256 values verified against upstream v26.2.2's
-- rpk_26.2.2_checksums.txt; the six lines use sha256sum's "hash  filename" format.
package = {
    spec = "2",

    name = "rpk",
    description = "Redpanda's command-line client for Kafka and Redpanda clusters",
    homepage = "https://redpanda.com",
    authors = {"Redpanda Data"},
    repo = "https://github.com/redpanda-data/redpanda",
    docs = "https://docs.redpanda.com/current/reference/rpk/",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"kafka", "streaming", "cli", "tools"},
    keywords = {"rpk", "redpanda", "kafka", "streaming", "cli"},

    programs = {"rpk"},
    xvm_enable = true,

    xpm = {
        linux = {
            source = "https://github.com/redpanda-data/redpanda/releases/download/v${version}/rpk-linux-${arch_alias}.zip",
            ["latest"] = { ref = "26.2.2" },
            ["26.2.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e4d5fa4b4a3ce8f773226ab8e87de1f71394a702aa955e2b2093012fe13f761e",
                    aarch64 = "111be6e5005d106cb760615d0fa8df0d5963303ac13195daca52cce7c711fcf1",
                },
            },
        },
        macosx = {
            source = "https://github.com/redpanda-data/redpanda/releases/download/v${version}/rpk-darwin-${arch_alias}.zip",
            ["latest"] = { ref = "26.2.2" },
            ["26.2.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "530c9a2ae8f99269c92785a9133919b5a5e83f96fa8f47cb5e742f53e8b1d6df",
                    aarch64 = "c9313e2ede62c95d05c6a627eaa6d0d89b12e819c5e487025de0275170620f14",
                },
            },
        },
        windows = {
            source = "https://github.com/redpanda-data/redpanda/releases/download/v${version}/rpk-windows-${arch_alias}.zip",
            ["latest"] = { ref = "26.2.2" },
            ["26.2.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "50db4983d1ff9586870c976f3b64aa0c4f2bc58e6ff1b6666756f99092e22f99",
                    aarch64 = "8618bde935942e1424138d2b1af02d21d4c23fb73162f66e1f1f393d63ee1d9d",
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

-- installed() reports the payload this recipe lands, so an already-installed
-- version is not re-downloaded and a half-extracted one is repaired.
function installed()
    local dir = pkginfo.install_dir()
    return os.isfile(dir .. "/rpk") or os.isfile(dir .. "/rpk.exe")
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then
        error("rpk: install_file is empty")
    end

    local dir = pkginfo.install_dir()
    local normalized = archive:gsub("\\", "/")
    local filename = normalized:match("([^/]+)$") or ""
    local parent = normalized:match("^(.*)/[^/]+$") or "."
    local stem = filename:gsub("%.zip$", "")
    local is_windows = normalized:match("rpk%-windows%-") ~= nil
        or tostring(dir):match("^[A-Za-z]:") ~= nil
    local exe = is_windows and "rpk.exe" or "rpk"
    local target = dir .. "/" .. exe

    -- xlings may already have extracted a flat zip beside the archive or into
    -- its archive-named directory. Prefer that payload without extracting twice.
    if not os.isfile(target) then
        local candidates = { parent .. "/" .. exe, parent .. "/" .. stem .. "/" .. exe }
        local staged
        for _, candidate in ipairs(candidates) do
            if os.isfile(candidate) then
                staged = candidate
                break
            end
        end

        if staged then
            os.tryrm(dir)
            fs.mkdir_p(dir)
            os.mv(staged, target)
        elseif is_windows then
            -- The shared helper uses the absolute Windows System32 tar.exe for zip.
            payload.unpack{}
        elseif os.isfile(archive) then
            os.tryrm(dir)
            fs.mkdir_p(dir)
            system.exec(string.format('unzip -q -o "%s" -d "%s"', archive, dir))
        else
            error("rpk: archive or extracted executable not found: " .. archive)
        end
    end

    if not is_windows then
        system.exec(string.format('chmod +x "%s"', target))
    end
    payload.require({ exe })
    return true
end

function config()
    xvm.add("rpk", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("rpk")
    return true
end
