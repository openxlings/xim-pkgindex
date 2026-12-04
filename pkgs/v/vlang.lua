-- Official 0.5.2 release ZIPs all contain a v/ root, including the compiler,
-- standard library and bundled Tiny C compiler. SHA256s are GitHub asset digests.
package = {
    spec = "2",
    name = "vlang",
    description = "The V programming language compiler and standard library",
    homepage = "https://vlang.io",
    authors = {"V contributors"},
    licenses = {"MIT"},
    repo = "https://github.com/vlang/v",
    docs = "https://docs.vlang.io",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"development", "compiler"},
    keywords = {"v", "vlang", "compiler", "programming-language"},
    programs = {"v"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/vlang/v/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/vlang/v/releases/download/${tag}/v_linux.zip",
                        aarch64 = "https://github.com/vlang/v/releases/download/${tag}/v_linux_arm64.zip",
                    },
                    macosx = {
                        x86_64 = "https://github.com/vlang/v/releases/download/${tag}/v_macos_x86_64.zip",
                        aarch64 = "https://github.com/vlang/v/releases/download/${tag}/v_macos_arm64.zip",
                    },
                    windows = {
                        x86_64 = "https://github.com/vlang/v/releases/download/${tag}/v_windows.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            ["latest"] = { ref = "0.5.2" },
            ["0.5.2"] = {
                x86_64 = {
                    url = "https://github.com/vlang/v/releases/download/0.5.2/v_linux.zip",
                    sha256 = "86caf9e70c3342d48ef19eb4f6c47b709f18c90ae86255520d5c29df6b482e23",
                },
                aarch64 = {
                    url = "https://github.com/vlang/v/releases/download/0.5.2/v_linux_arm64.zip",
                    sha256 = "7e102f0ecc722bc59fea83ab1c99ae49c2f7be8f30abee9443220e452a439ed3",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "0.5.2" },
            ["0.5.2"] = {
                x86_64 = {
                    url = "https://github.com/vlang/v/releases/download/0.5.2/v_macos_x86_64.zip",
                    sha256 = "de19ef02874aec502f091b75e504e4836da38f627ddf7f7f9ecf6e8cf262f9d0",
                },
                aarch64 = {
                    url = "https://github.com/vlang/v/releases/download/0.5.2/v_macos_arm64.zip",
                    sha256 = "e539a8dc3aeea47267f3cf00c25c4f0a364d8037fb13f5379d2a574a7abac8ee",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "0.5.2" },
            ["0.5.2"] = {
                x86_64 = {
                    url = "https://github.com/vlang/v/releases/download/0.5.2/v_windows.zip",
                    sha256 = "5f1d619b6b04a2b54b4ad21826a25bdcba2acf75a941c8f72fc95672b6b064ca",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files(ext)
    return {
        "v" .. ext, "v.mod", "vlib/builtin/builtin.v", "cmd/v/v.v",
        "thirdparty/tcc/tcc.exe", "thirdparty/tcc/lib/libgc.a",
    }
end

function installed()
    return payload.present(required_files(""))
        or payload.present(required_files(".exe"))
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    payload.unpack{ extracted = "v", strip = 1 }
    return payload.require(required_files(archive:match("v_windows%.zip$") and ".exe" or ""))
end

function config()
    xvm.add("vlang", { type = "group" })
    xvm.add("v", { bindir = pkginfo.install_dir(), binding = "vlang@" .. pkginfo.version() })
    return true
end

function uninstall()
    xvm.remove("v")
    xvm.remove("vlang")
    return true
end
