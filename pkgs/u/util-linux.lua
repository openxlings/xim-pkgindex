package = {
    spec = "3",

    homepage = "https://github.com/util-linux/util-linux",
    name = "util-linux",
    description = "util-linux shared libraries: libmount, libblkid, libuuid",

    authors = {"Karel Zak and the util-linux contributors"},
    licenses = {"LGPL-2.1-or-later", "BSD-3-Clause"},
    repo = "https://github.com/util-linux/util-linux",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"lib", "system"},
    keywords = {"libmount", "libblkid", "libuuid", "util-linux", "lib"},



    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/util-linux/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/xlings-res/util-linux/releases/download/${version}/util-linux-${version}-linux-x86_64.tar.gz",
                            aarch64 = "https://github.com/xlings-res/util-linux/releases/download/${version}/util-linux-${version}-linux-aarch64.tar.gz",
                        },
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            x86_64 = "https://gitcode.com/xlings-res/util-linux/releases/download/${version}/util-linux-${version}-linux-x86_64.tar.gz",
                            aarch64 = "https://gitcode.com/xlings-res/util-linux/releases/download/${version}/util-linux-${version}-linux-aarch64.tar.gz",
                        },
                    },
                    required = true,
                },
            },
            verify = "sha256-sidecar",
        },
    },

    xpm = {
        linux = {
            strip = 1,
            deps = { "xim:glibc@>=2.38" },
            -- elfpatch reads this from each dependency and writes the
            -- consumer's RPATH, which is what makes the stack resolve without
            -- anyone setting LD_LIBRARY_PATH.
            exports = {
                runtime = { libdirs = { "lib" } },
            },
            ["latest"] = { ref = "2.40.2" },
            ["2.40.2"] = {

                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/util-linux/releases/download/2.40.2/util-linux-2.40.2-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/util-linux/releases/download/2.40.2/util-linux-2.40.2-linux-x86_64.tar.gz",
                    },
                    sha256 = "f449a2f3c518c94058bbbfff9d8230a1b82293b0586954a730bf988734c0e551",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/util-linux/releases/download/2.40.2/util-linux-2.40.2-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/util-linux/releases/download/2.40.2/util-linux-2.40.2-linux-aarch64.tar.gz",
                    },
                    sha256 = "d16ff873bbe2e56fcdc6dc60ebfdd0aad98eb424b38bd82ffc7f9e4d07c9dd5a",
                },
            },
        },
    },
}

-- The libraries only, no programs.
--
-- What needs this is GLib: libgio-2.0.so.0 names libmount.so.1 in its
-- DT_NEEDED, so before this package existed, `-lgio-2.0` inside a closed
-- SubOS failed with 24 undefined references to mnt_*@MOUNT_2.19 and the only
-- way to link gio was to reach for the host's copy. libblkid ships with it
-- because libmount names it in turn, and libuuid because util-linux's build
-- does not separate it.
--
-- The programs (mount, lsblk, fdisk, ...) are deliberately not built: they
-- pull in systemd, udev and PAM, none of which is in this index, and nothing
-- here consumes them.

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.libxpkg.path")
import("xim.pkgindex.sysroot")
import("xim.pkgindex.selfcontain")

function install()
    local dir = pkginfo.install_dir()

    -- Stamp this payload's own dependency closure onto its libraries, so they
    -- resolve from our payloads and not from the host's ld.so.cache.
    selfcontain.seal(dir)

    -- The .pc files were written by a --prefix=/usr build and say
    -- `libdir=/usr/lib` outright -- no ${prefix} to inherit a rewrite.
    sysroot.relocate_pkgconfig(dir, "lib/pkgconfig")
    return true
end

function config()
    local idir = pkginfo.install_dir()
    local binding = package.name .. "@" .. pkginfo.version()

    -- The binding root has to exist before anything binds to it: xvm refuses
    -- a registration whose binding names a node the recipe never registered
    -- ("registration binding root is not an exact batch node").
    xvm.add(package.name)

    sysroot.declare_libs(idir, "lib", binding, pkginfo.version())

    -- _tree, not declare_headers: these headers land in `usr/include` next to
    -- glibc's 130, and a directory asset is placed by rename(2) -- declaring
    -- the shared parent would replace what another package put there.
    if not sysroot.declare_headers_tree(idir, "include", "usr/include", binding) then
        sysroot.install_headers_tree(
            path.join(idir, "include"),
            path.join(system.subos_sysrootdir(), "usr", "include"))
    end

    sysroot.declare_pkgconfig(idir, "lib/pkgconfig", binding)
    return true
end

function uninstall()
    xvm.remove(package.name)

    -- Nothing by hand. xlings reclaims declared assets on every path that
    -- gives a release up -- full uninstall, detach, a re-registration that
    -- stops declaring a destination, and a `use` down to a smaller asset set
    -- (openxlings/xlings#423, fixed in 2026.8.26.1). The hand-written mirror
    -- that used to live here is gone; the numbers that justify its removal,
    -- and what an older client does without it, are on
    -- `sysroot.declare_headers` in libs/sysroot.lua.
    return true
end
