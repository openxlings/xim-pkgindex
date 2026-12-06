-- FileBrowser Quantum is gtsteffaniak/filebrowser, not filebrowser/filebrowser.
-- SHA256 values are the official v2.1.0-stable GitHub release asset digests.
-- These assets are bare executables; no archive extraction or service setup.
package = {
    spec = "2",
    name = "filebrowser-quantum",
    description = "FileBrowser Quantum: a modern web-based file manager",
    homepage = "https://filebrowserquantum.com",
    repo = "https://github.com/gtsteffaniak/filebrowser",
    docs = "https://filebrowserquantum.com/en/docs/",
    licenses = { "Apache-2.0" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "web" },
    keywords = { "filebrowser", "quantum", "files", "server" },
    programs = { "filebrowser", "filebrowser-quantum" },
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/gtsteffaniak/filebrowser/releases",
            -- Strip only the upstream stable channel suffix, never admit beta tags.
            tag = "v${version}-stable",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/gtsteffaniak/filebrowser/releases/download/${tag}/linux-amd64-filebrowser",
                            aarch64 = "https://github.com/gtsteffaniak/filebrowser/releases/download/${tag}/linux-arm64-filebrowser",
                        },
                        macosx = {
                            x86_64 = "https://github.com/gtsteffaniak/filebrowser/releases/download/${tag}/darwin-amd64-filebrowser",
                            aarch64 = "https://github.com/gtsteffaniak/filebrowser/releases/download/${tag}/darwin-arm64-filebrowser",
                        },
                        windows = {
                            x86_64 = "https://github.com/gtsteffaniak/filebrowser/releases/download/${tag}/filebrowser.exe",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/gtsteffaniak/filebrowser/releases/download/v${version}-stable/linux-${arch_alias}-filebrowser",
            ["latest"] = { ref = "2.1.0" },
            ["2.1.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "d63373fdb96c0b466f28a06a87bf4694c78c59cbe1830f8b36b091c9e367687a",
                    aarch64 = "069259f5b8e2f01c721bbe24a49286866c35d4f3868389a491d73b991d2edffa",
                },
            },
        },
        macosx = {
            source = "https://github.com/gtsteffaniak/filebrowser/releases/download/v${version}-stable/darwin-${arch_alias}-filebrowser",
            ["latest"] = { ref = "2.1.0" },
            ["2.1.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "d7ac9a22ed20338f9f109facd21d978c6d77032aec047cc25463ff569a58d736",
                    aarch64 = "af4fa12caf21a22a59704f5b4f92954123d6aa58da1bf2391565efd84adc3aea",
                },
            },
        },
        windows = {
            source = "https://github.com/gtsteffaniak/filebrowser/releases/download/v${version}-stable/filebrowser.exe",
            ["latest"] = { ref = "2.1.0" },
            ["2.1.0"] = {
                sha256 = {
                    x86_64 = "653637b683be14633d1fa8fb3e79d066a0d048f2fd17a5d8989649b68c57e2b4",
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

function installed()
    return payload.present({ "filebrowser" }) or payload.present({ "filebrowser.exe" })
end

function install()
    local src = pkginfo.install_file()
    local exe = tostring(src):lower():match("%.exe$") and "filebrowser.exe" or "filebrowser"
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(src, dir .. "/" .. exe)
    if exe == "filebrowser" then
        system.exec(string.format('chmod +x "%s"', dir .. "/" .. exe))
    end
    payload.require({ exe })
    return true
end

function config()
    xvm.add("filebrowser", { bindir = pkginfo.install_dir() })
    xvm.add("filebrowser-quantum", { bindir = pkginfo.install_dir(), alias = "filebrowser" })
    return true
end

function uninstall()
    xvm.remove("filebrowser-quantum")
    xvm.remove("filebrowser")
    return true
end
