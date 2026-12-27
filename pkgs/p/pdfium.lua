-- pdfium — PDFium, Chromium's PDF library: the shared library and its headers,
-- as bblanchon/pdfium-binaries builds them from tagged Chromium milestones.
-- Upstream PDFium publishes no release archive of its own (it builds inside a
-- Chromium checkout only), so this is the well-known third-party build.
--
-- mcpp-index's compat.pdfium binds this payload. Layout as the archive:
-- include/, lib/ (and bin/pdfium.dll on Windows), LICENSE, licenses/.
--
-- libpdfium.so needs libc, libm and libpthread (xim:glibc) and libgcc_s
-- (xim:gcc-runtime). The archive is flat, so install() extracts it into the
-- payload alone: the directory the client extracted it into is shared.
package = {
    spec = "2",
    name = "pdfium",
    description = "PDFium, Chromium's PDF rendering library (shared library and headers, built by bblanchon/pdfium-binaries)",
    homepage = "https://pdfium.googlesource.com/pdfium/",
    repo = "https://github.com/bblanchon/pdfium-binaries",
    licenses = {"BSD-3-Clause", "Apache-2.0"},
    type = "package",
    archs = {"aarch64", "x86_64"},
    status = "stable",
    categories = {"lib"},
    keywords = {"pdf", "pdfium"},
    xpm = {
        linux = {
            deps = { runtime = { "xim:gcc-runtime@15.1.0", "xim:glibc" } },
            exports = { runtime = { libdirs = { "lib" } } },
            ["latest"] = { ref = "8165" },
            ["8165"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/bblanchon/pdfium-binaries/releases/download/chromium/8165/pdfium-linux-x64.tgz",
                        CN = "https://gitcode.com/mcpp-res/pdfium/releases/download/8165/pdfium-linux-8165.tgz",
                    },
                    sha256 = "ba7865e16c0271daab75256790be06c26272190afe6e2a70eae0bb39bb99089c",
                },
            },
        },
        macosx = {
            exports = { runtime = { libdirs = { "lib" } } },
            ["latest"] = { ref = "8165" },
            ["8165"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/bblanchon/pdfium-binaries/releases/download/chromium/8165/pdfium-mac-arm64.tgz",
                        CN = "https://gitcode.com/mcpp-res/pdfium/releases/download/8165/pdfium-macosx-8165.tgz",
                    },
                    sha256 = "112e74d717f3e0310273b70f3c8780e8a61ff11b34834124465c8305c841d350",
                },
            },
        },
        windows = {
            exports = { runtime = { libdirs = { "bin" } } },
            ["latest"] = { ref = "8165" },
            ["8165"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/bblanchon/pdfium-binaries/releases/download/chromium/8165/pdfium-win-x64.tgz",
                        CN = "https://gitcode.com/mcpp-res/pdfium/releases/download/8165/pdfium-windows-8165.tgz",
                    },
                    sha256 = "ca7338ae7779b8b1b82f4580305c4d762d214f8df1d54b47647fe3cc75989ded",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.winpath")

function install()
    local dir = pkginfo.install_dir()
    local archive = tostring(pkginfo.install_file())
    os.tryrm(dir)
    os.mkdir(dir)
    if os.host() == "windows" then
        -- Windows' own tar, named by path: a bare `tar` is whichever one PATH
        -- finds first. The line starts with the unquoted tar.exe path.
        local sysroot = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
        local systar = sysroot .. "\\System32\\tar.exe"
        -- exec-quoting-ok: the first token is the system's tar.exe, which cmd.exe must see unquoted
        system.exec(string.format('%s -xf "%s" -C "%s"', systar, winpath.native(archive), winpath.native(dir)))
    else
        system.exec(string.format([[tar -xf "%s" -C "%s"]], archive, dir))
    end
    return os.isfile(path.join(dir, "include", "fpdfview.h"))
end

function config()
    xvm.add(package.name, { type = "group" })
    return true
end

function uninstall()
    xvm.remove(package.name)
    return true
end
