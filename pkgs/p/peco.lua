package = {
    spec = "2",
    name = "peco",
    description = "Interactive filtering tool for the terminal",
    homepage = "https://github.com/peco/peco",
    repo = "https://github.com/peco/peco",
    licenses = {"MIT"},

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "text-processing"},
    keywords = {"peco", "filter", "interactive", "fuzzy", "terminal"},

    programs = {"peco"},
    xvm_enable = true,

    -- v0.6.0 is maintained manually until the release's checksums.txt and
    -- flat archive layout are supported by the updater's asset inspection.
    xpm = {
        linux = {
            source = "https://github.com/peco/peco/releases/download/v${version}/peco_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.6.0" },
            ["0.6.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "93d4418ab1261eb723a1f614c2e652c9e912885cff7d969f913c0686459c62e8",
                    aarch64 = "035184a97026f79dbc6571a3bf5f74586c523e4485c034322e93820e3f135494",
                },
            },
        },
        macosx = {
            source = "https://github.com/peco/peco/releases/download/v${version}/peco_${version}_darwin_${arch_alias}.zip",
            ["latest"] = { ref = "0.6.0" },
            ["0.6.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "89db4861044958f0ebe349b5009137fa8323390b6ff5c19f2ccbb578a6b03e54",
                    aarch64 = "778a4ed7b254294451b5ec1695097e72ce0c70b2e753ee32bfde2158a72c4ed7",
                },
            },
        },
        windows = {
            source = "https://github.com/peco/peco/releases/download/v${version}/peco_${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "0.6.0" },
            ["0.6.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "5bd9aa4bc02338a6ec8ab1ef212c7b2e54c23e2416254c7681f03e9fa6857863",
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

function installed()
    return payload.present({"peco"}) or payload.present({"peco.exe"})
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then
        error("peco: install_file is empty")
    end

    local dir = pkginfo.install_dir()
    local normalized = archive:gsub("\\\\", "/")
    local parent = normalized:match("^(.*)/[^/]+$") or "."
    local is_windows = normalized:match("windows") ~= nil
    local is_zip = normalized:match("%.zip$") ~= nil
    local executable = is_windows and "peco.exe" or "peco"
    local pre_extracted = parent .. "/" .. executable

    os.tryrm(dir)
    fs.mkdir_p(dir)

    -- All upstream archives are flat: Changes, README.md and the executable
    -- are at the archive root. Linux archives are tar.gz; macOS archives are
    -- zip files and are extracted with the host's unzip utility. Windows zip
    -- extraction is delegated to payload.unpack, which pins the native
    -- %SystemRoot%\\System32\\tar.exe rather than PATH's potentially GNU tar.
    if os.isfile(archive) then
        if is_windows then
            payload.unpack{}
        elseif is_zip then
            system.exec(string.format('unzip -q -o "%s" -d "%s"', normalized, dir))
        else
            system.exec(string.format('tar -xzf "%s" -C "%s"', normalized, dir))
        end
    elseif os.isfile(pre_extracted) then
        os.mv(pre_extracted, dir .. "/" .. executable)
    else
        error("peco: neither archive (" .. archive .. ") nor extracted executable exists")
    end

    if not is_windows then
        system.exec(string.format('chmod +x "%s"', dir .. "/" .. executable))
    end
    payload.require({executable})
    return true
end

function config()
    xvm.add("peco", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("peco")
    return true
end
