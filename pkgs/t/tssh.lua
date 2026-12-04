-- Official v0.1.28 archives have one platform-specific wrapper directory.
-- All six SHA256 values were checked against downloaded upstream assets.
package = {
    spec = "2",
    name = "tssh",
    description = "An enhanced OpenSSH-compatible client with interactive host selection and file transfer",
    homepage = "https://github.com/trzsz/trzsz-ssh",
    repo = "https://github.com/trzsz/trzsz-ssh",
    docs = "https://github.com/trzsz/trzsz-ssh#readme",
    authors = {"The Trzsz SSH Authors"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "network"},
    keywords = {"ssh", "tssh", "trzsz", "terminal", "file-transfer"},
    programs = {"tssh"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/trzsz/trzsz-ssh/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/trzsz/trzsz-ssh/releases/download/${tag}/tssh_${version}_linux_x86_64.tar.gz",
                        aarch64 = "https://github.com/trzsz/trzsz-ssh/releases/download/${tag}/tssh_${version}_linux_aarch64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/trzsz/trzsz-ssh/releases/download/${tag}/tssh_${version}_macos_x86_64.tar.gz",
                        aarch64 = "https://github.com/trzsz/trzsz-ssh/releases/download/${tag}/tssh_${version}_macos_aarch64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/trzsz/trzsz-ssh/releases/download/${tag}/tssh_${version}_windows_x86_64.zip",
                        aarch64 = "https://github.com/trzsz/trzsz-ssh/releases/download/${tag}/tssh_${version}_windows_aarch64.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/trzsz/trzsz-ssh/releases/download/v${version}/tssh_${version}_linux_${arch}.tar.gz",
            ["latest"] = { ref = "0.1.28" },
            ["0.1.28"] = {
                sha256 = {
                    x86_64 = "395b9fb17042f275daf53cd4bea0eb6cb5cc90e9dba3bcc13039162d45a6c6f2",
                    aarch64 = "7e11aec19da85bc78b14b0a708e2efd8ca00490518e75cc14d1ea8252fca1e8c",
                },
            },
        },
        macosx = {
            source = "https://github.com/trzsz/trzsz-ssh/releases/download/v${version}/tssh_${version}_macos_${arch}.tar.gz",
            ["latest"] = { ref = "0.1.28" },
            ["0.1.28"] = {
                sha256 = {
                    x86_64 = "a3d4011d6d0f5bfb1db97d70f1cc1cc689d888b62c873a061cd7e7cd93d96700",
                    aarch64 = "3495b813620a9f1a5bd7be695fe93e6cf1bfe0643d9b7fa9d87a36485d66afe2",
                },
            },
        },
        windows = {
            source = "https://github.com/trzsz/trzsz-ssh/releases/download/v${version}/tssh_${version}_windows_${arch}.zip",
            ["latest"] = { ref = "0.1.28" },
            ["0.1.28"] = {
                sha256 = {
                    x86_64 = "c2e87636ba4dc0aee2e246f331c45b194fd0e305b08598647a5e2c6fbebc4c53",
                    aarch64 = "ae50db62929afcf4b294dca86224eb9e904811f8121d201c4a2e7c488519341f",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

function installed()
    return payload.present({"tssh"}) or payload.present({"tssh.exe"})
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local filename = archive:match("([^/]+)$")
    local extracted = filename:gsub("%.tar%.gz$", ""):gsub("%.zip$", "")
    payload.unpack{extracted = extracted, strip = 1}
    payload.require({archive:match("%.zip$") and "tssh.exe" or "tssh"})
    return true
end

function config()
    xvm.add("tssh", {bindir = pkginfo.install_dir()})
    return true
end

function uninstall()
    xvm.remove("tssh")
    return true
end
