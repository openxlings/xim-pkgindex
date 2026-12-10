-- Official v0.2.51 raw Linux binaries; both SHA256 values match GitHub's
-- release-asset digests and independent downloads. No macOS/Windows assets.
-- Installs a command only: never enables a scheduler or writes a crontab.

package = {
    spec = "2",
    name = "supercronic",
    description = "A crontab-compatible job runner designed for containers",
    homepage = "https://github.com/aptible/supercronic",
    repo = "https://github.com/aptible/supercronic",
    docs = "https://github.com/aptible/supercronic#readme",
    authors = {"Aptible"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "tools"},
    keywords = {"cron", "crontab", "scheduler", "containers"},
    programs = {"supercronic"},
    xvm_enable = true,

    -- Manually maintained: recheck release-asset digests and the non-running
    -- -test validation behavior before adopting each upstream binary release.
    xpm = {
        linux = {
            source = "https://github.com/aptible/supercronic/releases/download/v${version}/supercronic-linux-${arch_alias}",
            ["latest"] = { ref = "0.2.51" },
            ["0.2.51"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "cc232108374e8e2b537045f2d5eaa1229f619db314c3ba6a14d38b35dc0aa123",
                    aarch64 = "4ae22576a78223d8ccdf5f3b3660a5cbb5288416bf0ca96afc4a36d195932b94",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.system")
import("xim.pkgindex.payload")

local required_files = {"supercronic"}

function installed()
    return payload.present(required_files)
end

function install()
    local dir = pkginfo.install_dir()
    local target = dir .. "/supercronic"
    os.tryrm(dir)
    os.mkdir(dir)
    os.mv(pkginfo.install_file(), target)
    system.exec(string.format('chmod +x "%s"', target))
    return payload.require(required_files)
end

function config()
    xvm.add("supercronic", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("supercronic")
    return true
end
