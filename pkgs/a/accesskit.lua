-- accesskit — AccessKit's C bindings (accesskit-c), upstream's release archive:
-- the header and, for each platform it supports, a static and a shared library
-- built by upstream's own CI from the tagged source.
--
-- mwrap's and mcpp-index's compat.accesskit bind this payload. One archive
-- serves every platform; the payload keeps its layout (include/, lib/<os>/
-- <arch>/{static,shared}/). No Linux arm64 build is published upstream.
--
-- The library is Rust; the archive is the artifact. Nothing is built here.
-- On Linux the shared library needs libc (xim:glibc) and libgcc_s
-- (xim:gcc-runtime).
package = {
    spec = "2",
    name = "accesskit",
    description = "AccessKit C bindings: one accessibility tree served to UIA, NSAccessibility and AT-SPI (prebuilt libraries)",
    homepage = "https://accesskit.dev",
    repo = "https://github.com/AccessKit/accesskit-c",
    licenses = {"MIT", "Apache-2.0"},
    type = "package",
    archs = {"aarch64", "x86_64"},
    status = "stable",
    categories = {"lib"},
    keywords = {"accessibility", "a11y", "accesskit"},
    xpm = {
        linux = {
            deps = { runtime = { "xim:gcc-runtime@15.1.0", "xim:glibc" } },
            exports = { runtime = { libdirs = { "lib/linux/x86_64/shared" } } },
            ["latest"] = { ref = "0.23.1" },
            ["0.23.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/AccessKit/accesskit-c/releases/download/0.23.1/accesskit-c-0.23.1.zip",
                        CN = "https://gitcode.com/mcpp-res/accesskit/releases/download/0.23.1/accesskit-0.23.1.zip",
                    },
                    sha256 = "35b7ca8a6f1e038b5da35e1e9e5a0adaed9bfcf21e1496d29598fbbadcc7043f",
                },
            },
        },
        macosx = {
            exports = { runtime = { libdirs = { "lib/macos/arm64/shared" } } },
            ["latest"] = { ref = "0.23.1" },
            ["0.23.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/AccessKit/accesskit-c/releases/download/0.23.1/accesskit-c-0.23.1.zip",
                        CN = "https://gitcode.com/mcpp-res/accesskit/releases/download/0.23.1/accesskit-0.23.1.zip",
                    },
                    sha256 = "35b7ca8a6f1e038b5da35e1e9e5a0adaed9bfcf21e1496d29598fbbadcc7043f",
                },
            },
        },
        windows = {
            exports = { runtime = { libdirs = { "lib/windows/x86_64/msvc/shared" } } },
            ["latest"] = { ref = "0.23.1" },
            ["0.23.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/AccessKit/accesskit-c/releases/download/0.23.1/accesskit-c-0.23.1.zip",
                        CN = "https://gitcode.com/mcpp-res/accesskit/releases/download/0.23.1/accesskit-0.23.1.zip",
                    },
                    sha256 = "35b7ca8a6f1e038b5da35e1e9e5a0adaed9bfcf21e1496d29598fbbadcc7043f",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.log")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

function install()
    if not payload.unpack{ extracted = "accesskit-c-" .. pkginfo.version(), strip = 1 } then
        return false
    end
    if not os.isfile(path.join(pkginfo.install_dir(), "include", "accesskit.h")) then
        log.error("accesskit: the payload has no include/accesskit.h")
        return false
    end
    return true
end

function config()
    xvm.add(package.name, { type = "group" })
    return true
end

function uninstall()
    xvm.remove(package.name)
    return true
end
