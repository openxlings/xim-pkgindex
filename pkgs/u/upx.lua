-- Official UPX binaries. Linux remains static after unpacking the UPX stub;
-- Windows imports only KERNEL32.dll and the OS-provided msvcrt.dll.
-- Preserve LICENSE's special exception for compressed executables and COPYING.
-- No macOS binaries are published in this release.
package = {
    spec = "2",
    name = "upx",
    description = "The Ultimate Packer for eXecutables",
    homepage = "https://upx.github.io/",
    repo = "https://github.com/upx/upx",
    docs = "https://github.com/upx/upx/blob/devel/doc/upx.pod",
    authors = {"Markus F.X.J. Oberhumer", "Laszlo Molnar", "John F. Reiser"},
    licenses = {"GPL-2.0-or-later"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "compression"},
    keywords = {"upx", "executable", "packer", "compression"},
    programs = {"upx"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/upx/upx/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/upx/upx/releases/download/${tag}/upx-${version}-amd64_linux.tar.xz",
                            aarch64 = "https://github.com/upx/upx/releases/download/${tag}/upx-${version}-arm64_linux.tar.xz",
                        },
                        windows = {
                            x86_64 = "https://github.com/upx/upx/releases/download/${tag}/upx-${version}-win64.zip",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/upx
                GLOBAL = "https://github.com/upx/upx/releases/download/v${version}/upx-${version}-${arch_alias}_linux.tar.xz",
                CN = "https://gitcode.com/xlings-res/upx/releases/download/${version}/upx-${version}-${arch_alias}_linux.tar.xz",
            },
            ["latest"] = { ref = "5.3.1" },
            ["5.3.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "a559745c9de96101f77cab4a71c396556181b748fcade73e51cc5a6268dcecad",
                    aarch64 = "e227cff8f0458b9754c9fa8747d094237b34be0ad5466d6fc89d7cee542963a8",
                },
                revision = 1,
            },
        },
        windows = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/upx
                GLOBAL = "https://github.com/upx/upx/releases/download/v${version}/upx-${version}-win64.zip",
                CN = "https://gitcode.com/xlings-res/upx/releases/download/${version}/upx-${version}-win64.zip",
            },
            ["latest"] = { ref = "5.3.1" },
            ["5.3.1"] = {
                sha256 = {
                    x86_64 = "9ff51d1646153b33e8c595b02a4f042fe76be6e7f0abcb752918373ac1f9af04",
                },
                revision = 1,
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

function installed()
    return payload.present{"LICENSE", "COPYING", "README"}
        and (payload.present{"upx"} or payload.present{"upx.exe"})
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local root = archive:match("([^/]+)$"):gsub("%.tar%.xz$", ""):gsub("%.zip$", "")
    payload.unpack{ extracted = root, strip = 1 }
    if payload.present{"upx"} then
        shell.exec{"chmod", "+x", pkginfo.install_dir() .. "/upx"}
    end
    if not installed() then error("upx: executable or license files are missing") end
    return true
end

function config()
    xvm.add("upx", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("upx")
    return true
end
