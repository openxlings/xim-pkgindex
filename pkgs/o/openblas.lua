-- openblas — OpenBLAS, the official Windows x64 build from the project's
-- releases: bin/libopenblas.dll, lib/libopenblas.lib (the MSVC import
-- library) and include/.
--
-- Windows only: OpenBLAS builds through GNU Make, which has no path for the
-- MSVC ABI, so upstream's binary is the form a Windows consumer can use. On
-- Linux and macOS it is built from source by the packages that need it.
--
-- mwrap's and mcpp-index's compat.openblas bind this payload on Windows. The
-- DLL imports the Windows runtime and needs nothing else from this index.
package = {
    spec = "2",
    name = "openblas",
    description = "OpenBLAS (official Windows x64 build: DLL, import library, headers)",
    homepage = "http://www.openmathlib.org/OpenBLAS/",
    repo = "https://github.com/OpenMathLib/OpenBLAS",
    licenses = {"BSD-3-Clause"},
    type = "package",
    archs = {"x86_64"},
    status = "stable",
    categories = {"lib", "math"},
    keywords = {"blas", "openblas"},
    xpm = {
        windows = {
            exports = { runtime = { libdirs = { "bin" } } },
            ["latest"] = { ref = "0.3.33" },
            ["0.3.33"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/OpenMathLib/OpenBLAS/releases/download/v0.3.33/OpenBLAS-0.3.33-x64.zip",
                        CN = "https://gitcode.com/mcpp-res/openblas/releases/download/0.3.33/OpenBLAS-0.3.33-x64.zip",
                    },
                    sha256 = "7ad797ef0c9a5c42e28903bf726eaaaade307dafe187ff0e923d90cd4002780c",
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
    -- The zip has no root directory.
    if not payload.unpack{} then return false end
    if not os.isfile(path.join(pkginfo.install_dir(), "lib", "libopenblas.lib")) then
        log.error("openblas: the payload has no lib/libopenblas.lib")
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
