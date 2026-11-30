package = {
    spec = "2",
    name = "television",
    description = "A fast and portable general-purpose fuzzy finder for the terminal",
    homepage = "https://github.com/alexpasmantier/television",
    repo = "https://github.com/alexpasmantier/television",
    docs = "https://github.com/alexpasmantier/television#readme",
    licenses = {"MIT"},

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "search", "tools"},
    keywords = {"television", "tv", "fuzzy-finder", "terminal"},
    programs = {"tv"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/alexpasmantier/television/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/alexpasmantier/television/releases/download/${tag}/tv-${tag}-x86_64-unknown-linux-gnu.tar.gz",
                            aarch64 = "https://github.com/alexpasmantier/television/releases/download/${tag}/tv-${tag}-aarch64-unknown-linux-gnu.tar.gz",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            -- x86_64 needs GLIBC_2.39; aarch64 needs GLIBC_2.18. The Linux
            -- GNU assets also dynamically link libgcc_s.so.1.
            deps = { runtime = { "xim:glibc@>=2.39", "xim:gcc-runtime" } },
            source = "https://github.com/alexpasmantier/television/releases/download/${version}/tv-${version}-${arch}-unknown-linux-gnu.tar.gz",
            ["latest"] = { ref = "0.15.9" },
            ["0.15.9"] = {
                sha256 = {
                    x86_64 = "87d47d071f3c3bac939b1e9b2c63e45c299c9ad31cf8711f63dede614d0c6608",
                    aarch64 = "78a246170c9d83bea0f0c4a3fa8c9bc5cee80bbe66d34946d06fdc5a17a2cd1a",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

-- Each GNU archive expands to a version/architecture directory containing tv.
function install()
    local extracted = assert(pkginfo.install_file():match("([^/]+)%.tar%.gz$"),
        "television: expected an upstream .tar.gz archive")
    payload.unpack({ extracted = extracted })
    return payload.require({ "tv", "LICENSE" })
end

function config()
    xvm.add("television", { type = "group" })
    xvm.add("tv", {
        bindir = pkginfo.install_dir(),
        binding = "television@" .. pkginfo.version(),
    })
    return true
end

function uninstall()
    xvm.remove("tv")
    xvm.remove("television")
    return true
end
