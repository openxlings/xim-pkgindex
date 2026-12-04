-- xplr: official v1.2.2 binaries, verified against upstream SHA256 sidecars.
-- All four archives contain a single executable at the archive root.
-- Linux binaries require GLIBC_2.39 and libgcc_s; xlings supplies their runtimes.
-- No user configuration is created; xplr's built-in defaults remain available.
package = {
    spec = "2",
    name = "xplr",
    description = "A hackable, minimal, fast TUI file explorer",
    homepage = "https://xplr.dev",
    authors = {"Arijit Basu"},
    licenses = {"MIT"},
    repo = "https://github.com/sayanarijit/xplr",
    docs = "https://xplr.dev/en/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "tools", "file-manager"},
    keywords = {"xplr", "file-explorer", "tui", "rust", "lua"},
    programs = {"xplr"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/sayanarijit/xplr/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/sayanarijit/xplr/releases/download/${tag}/xplr-linux.tar.gz",
                        aarch64 = "https://github.com/sayanarijit/xplr/releases/download/${tag}/xplr-linux-aarch64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/sayanarijit/xplr/releases/download/${tag}/xplr-macos.tar.gz",
                        aarch64 = "https://github.com/sayanarijit/xplr/releases/download/${tag}/xplr-macos-aarch64.tar.gz",
                    },
                } },
            },
        },
    },

    xpm = {
        source = "https://github.com/sayanarijit/xplr/releases/download/v${version}/xplr-${arch_alias}.tar.gz",
        linux = {
            deps = { runtime = {"xim:glibc@>=2.39", "xim:gcc-runtime@15.1.0"} },
            ["latest"] = { ref = "1.2.2" },
            ["1.2.2"] = {
                arch_alias = { x86_64 = "linux", aarch64 = "linux-aarch64" },
                sha256 = {
                    x86_64 = "3e0b6681d9155dc7201d0a964511fafaefe9a4c777ed19443738c5d7bd14ee3a",
                    aarch64 = "bda62fc9bf323e25e5e667c584e44328ca481981f72cafd3c2441107fc7a3755",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "1.2.2" },
            ["1.2.2"] = {
                arch_alias = { x86_64 = "macos", aarch64 = "macos-aarch64" },
                sha256 = {
                    x86_64 = "b3428131bd657cbf04be7005a8bd2fb5578898f71b1b2dfcf09c99fda8ba66fa",
                    aarch64 = "4f5ad87592478341f575bda135f364d82be91554edc70566f71571236c8fd3ad",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")

function installed()
    return os.isfile(pkginfo.install_dir() .. "/xplr")
end

function install()
    local archive = pkginfo.install_file()
    local dir = pkginfo.install_dir()
    local parent = archive:match("^(.*)/[^/]+$") or "."
    os.tryrm(dir)
    fs.mkdir_p(dir)
    -- Re-extract the flat archive rather than moving the shared download directory.
    if os.isfile(archive) then
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
    elseif os.isfile(parent .. "/xplr") then
        os.mv(parent .. "/xplr", dir .. "/xplr")
    else
        error("xplr: missing archive and extracted executable beside " .. archive)
    end
    if not installed() then
        error("xplr: missing executable in " .. dir)
    end
    system.exec(string.format('chmod +x "%s/xplr"', dir))
    return true
end

function config()
    xvm.add("xplr", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("xplr")
    return true
end
