-- Lapce v0.4.6 official Linux archives; hashes were computed from the
-- corresponding bytes downloaded from the upstream GitHub release. Maintained
-- manually because xpkgindex-update is unavailable in the authoring environment.
package = {
    spec = "2",
    name = "lapce",
    description = "Lightning-fast and powerful code editor written in Rust",
    homepage = "https://lapce.dev/",
    repo = "https://github.com/lapce/lapce",
    docs = "https://docs.lapce.dev/",
    licenses = {"Apache-2.0"},

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"development", "editors"},
    keywords = {"lapce", "editor", "ide", "gui", "rust"},
    programs = {"lapce"},
    xvm_enable = true,

    ci = { mirror = true },

    xpm = {
        linux = {
            source = "https://github.com/lapce/lapce/releases/download/v${version}/lapce-linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.4.6" },
            ["0.4.6"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "7a0945e6862bbe207316ba05ac5d634fc8a55069b61e4ec8989af632250d0984",
                    aarch64 = "7a249eb41bc9f8ddbd94abb51ccdc1d233e33927e6eb9c63e103ea1d9c1530ec",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")

function installed()
    return os.isfile(pkginfo.install_dir() .. "/lapce")
end

function install()
    local archive = tostring(pkginfo.install_file())
    -- xlings extracts into the shared runtime directory beside the archive.
    local extracted = archive:match("^(.*)/[^/]+$") .. "/Lapce"
    local source = extracted
    local dir = pkginfo.install_dir()

    os.tryrm(dir)
    os.mv(source, dir)
    assert(os.isfile(dir .. "/lapce"), "lapce: missing upstream executable")
    return true
end

function config()
    xvm.add("lapce", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("lapce")
    return true
end
