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
            ["latest"] = { ref = "0.1.29" },
            ["0.1.28"] = {
                sha256 = {
                    x86_64 = "395b9fb17042f275daf53cd4bea0eb6cb5cc90e9dba3bcc13039162d45a6c6f2",
                    aarch64 = "7e11aec19da85bc78b14b0a708e2efd8ca00490518e75cc14d1ea8252fca1e8c",
                },
            },
            ["0.1.29"] = {
                x86_64 = {
                    url = "https://github.com/trzsz/trzsz-ssh/releases/download/v0.1.29/tssh_0.1.29_linux_x86_64.tar.gz",
                    sha256 = "638a19d07798623dcb841fdf607f3440e4cb9d963150e9ad2dee92c8b91a198b",
                },
                aarch64 = {
                    url = "https://github.com/trzsz/trzsz-ssh/releases/download/v0.1.29/tssh_0.1.29_linux_aarch64.tar.gz",
                    sha256 = "a9e2b3586cd7bbcce745be5bdfbe52d50a14cdc763aa7197f31c143f743b5ac1",
                },
            },
        },
        macosx = {
            source = "https://github.com/trzsz/trzsz-ssh/releases/download/v${version}/tssh_${version}_macos_${arch}.tar.gz",
            ["latest"] = { ref = "0.1.29" },
            ["0.1.28"] = {
                sha256 = {
                    x86_64 = "a3d4011d6d0f5bfb1db97d70f1cc1cc689d888b62c873a061cd7e7cd93d96700",
                    aarch64 = "3495b813620a9f1a5bd7be695fe93e6cf1bfe0643d9b7fa9d87a36485d66afe2",
                },
            },
            ["0.1.29"] = {
                x86_64 = {
                    url = "https://github.com/trzsz/trzsz-ssh/releases/download/v0.1.29/tssh_0.1.29_macos_x86_64.tar.gz",
                    sha256 = "859f3b77dc56a48e2e24d6088e61299b67765f4ae0915749fac97cae9d552d49",
                },
                aarch64 = {
                    url = "https://github.com/trzsz/trzsz-ssh/releases/download/v0.1.29/tssh_0.1.29_macos_aarch64.tar.gz",
                    sha256 = "9266290556b7eba4d171372d135a94cfee8763d6a694b64deb14007d3a621a4e",
                },
            },
        },
        windows = {
            source = "https://github.com/trzsz/trzsz-ssh/releases/download/v${version}/tssh_${version}_windows_${arch}.zip",
            ["latest"] = { ref = "0.1.29" },
            ["0.1.28"] = {
                sha256 = {
                    x86_64 = "c2e87636ba4dc0aee2e246f331c45b194fd0e305b08598647a5e2c6fbebc4c53",
                    aarch64 = "ae50db62929afcf4b294dca86224eb9e904811f8121d201c4a2e7c488519341f",
                },
            },
            ["0.1.29"] = {
                x86_64 = {
                    url = "https://github.com/trzsz/trzsz-ssh/releases/download/v0.1.29/tssh_0.1.29_windows_x86_64.zip",
                    sha256 = "8243cae788eb0b4daee4c99514699a0974545b9d1952a7aad2bb016f93992ed2",
                },
                aarch64 = {
                    url = "https://github.com/trzsz/trzsz-ssh/releases/download/v0.1.29/tssh_0.1.29_windows_aarch64.zip",
                    sha256 = "d417822ddb8f84a548a80ab1b174bbf4f25c41c17fc019e4a7b247b518f2e665",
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
