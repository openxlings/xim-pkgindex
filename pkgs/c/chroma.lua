-- Chroma's official archives are flat: chroma[.exe], COPYING and README.md.
-- All six archives match v3.1.0/chroma-3.1.0-checksums.txt.
-- COPYING licenses Chroma under MIT and the embedded Liberation Mono font
-- under OFL-1.1; preserve the complete notice rather than GitHub's NOASSERTION.

package = {
    spec = "2",
    name = "chroma",
    description = "General-purpose syntax highlighter with HTML, terminal and SVG output",
    homepage = "https://github.com/alecthomas/chroma",
    authors = {"Alec Thomas"},
    licenses = {"MIT", "OFL-1.1"},
    repo = "https://github.com/alecthomas/chroma",
    docs = "https://github.com/alecthomas/chroma#command-line-interface",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "cli"},
    keywords = {"chroma", "syntax", "highlighting", "html", "terminal", "svg"},
    programs = {"chroma"},
    xvm_enable = true,
    ci = { mirror = true },

    -- Only official GLOBAL resources; no CN mirror has been verified.
    extensions = {
        autoupdate = {
            source = "https://github.com/alecthomas/chroma/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/alecthomas/chroma/releases/download/${tag}/chroma-${version}-linux-amd64.tar.gz",
                            aarch64 = "https://github.com/alecthomas/chroma/releases/download/${tag}/chroma-${version}-linux-arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/alecthomas/chroma/releases/download/${tag}/chroma-${version}-darwin-amd64.tar.gz",
                            aarch64 = "https://github.com/alecthomas/chroma/releases/download/${tag}/chroma-${version}-darwin-arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/alecthomas/chroma/releases/download/${tag}/chroma-${version}-windows-amd64.tar.gz",
                            aarch64 = "https://github.com/alecthomas/chroma/releases/download/${tag}/chroma-${version}-windows-arm64.tar.gz",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/alecthomas/chroma/releases/download/v${version}/chroma-${version}-linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "3.1.0" },
            ["3.1.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "a66bbe524cb0896a049ddb0913285a53567037c3b4627d52329844c6748a8d25",
                    aarch64 = "0bf42139bed723247afeea691cfb62671df6625c31532b06b7405d033f1a4cca",
                },
            },
        },
        macosx = {
            source = "https://github.com/alecthomas/chroma/releases/download/v${version}/chroma-${version}-darwin-${arch_alias}.tar.gz",
            ["latest"] = { ref = "3.1.0" },
            ["3.1.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "6e3d28decf3a21b3ca7e82918e39ac4d1bf84c257f688d74f940d98537826165",
                    aarch64 = "c9acc4d29548d0a73467ab5f51b28707aba99ffcd77c488b209ecd639fd6468d",
                },
            },
        },
        windows = {
            source = "https://github.com/alecthomas/chroma/releases/download/v${version}/chroma-${version}-windows-${arch_alias}.tar.gz",
            ["latest"] = { ref = "3.1.0" },
            ["3.1.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "87897ea056c00e60bdb82b80515bf4e9040983b5bff33cae3ccb88b51e77c923",
                    aarch64 = "8a5920e1201de2f1e7169d015b3d3e0f01d65a2ded6e71ccc70b41056b4302db",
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
import("xim.pkgindex.winpath")

local function required_files(exe)
    return { exe, "COPYING", "README.md" }
end

function installed()
    return payload.present(required_files("chroma"))
        or payload.present(required_files("chroma.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" or not os.isfile(archive) then
        error("chroma: archive not found: " .. archive)
    end
    local dir = pkginfo.install_dir()
    local is_win = archive:find("-windows-", 1, true) ~= nil
    os.tryrm(dir)
    fs.mkdir_p(dir)
    if is_win then
        local tar = winpath.native((os.getenv("SystemRoot") or "C:/Windows") .. "/System32/tar.exe")
        system.exec(string.format('"%s" -xzf "%s" -C "%s"',
            tar, winpath.native(archive), winpath.native(dir)))
    else
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
        if os.isfile(dir .. "/chroma") then
            system.exec(string.format('chmod +x "%s/chroma"', dir))
        end
    end
    payload.require(required_files(is_win and "chroma.exe" or "chroma"))
    return true
end

function config()
    xvm.add("chroma", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("chroma")
    return true
end
