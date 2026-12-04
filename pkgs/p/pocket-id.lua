package = {
    spec = "2",
    name = "pocket-id",
    description = "Self-hosted OpenID Connect provider with passkey authentication",
    homepage = "https://pocket-id.org",
    repo = "https://github.com/pocket-id/pocket-id",
    docs = "https://pocket-id.org/docs/setup/installation",
    authors = { "Pocket ID contributors" },
    licenses = { "BSD-2-Clause" },

    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "security", "self-hosted", "tools" },
    keywords = { "pocket-id", "oidc", "oauth2", "passkey", "identity" },

    programs = { "pocket-id" },
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/pocket-id/pocket-id/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/pocket-id/pocket-id/releases/download/${tag}/pocket-id_linux_amd64",
                        aarch64 = "https://github.com/pocket-id/pocket-id/releases/download/${tag}/pocket-id_linux_arm64",
                    },
                    macosx = {
                        x86_64 = "https://github.com/pocket-id/pocket-id/releases/download/${tag}/pocket-id_darwin_amd64",
                        aarch64 = "https://github.com/pocket-id/pocket-id/releases/download/${tag}/pocket-id_darwin_arm64",
                    },
                    windows = {
                        x86_64 = "https://github.com/pocket-id/pocket-id/releases/download/${tag}/pocket-id_windows_amd64.exe",
                        aarch64 = "https://github.com/pocket-id/pocket-id/releases/download/${tag}/pocket-id_windows_arm64.exe",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/pocket-id/pocket-id/releases/download/v${version}/pocket-id_linux_${arch_alias}",
            ["latest"] = { ref = "2.19.3" },
            ["2.19.3"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "9c70adaaa4e4490c8b4db882de724f8a0672573ca50ba59d5250d3b40ab72a6b",
                    aarch64 = "83bc97832f5f52bb17a3e0dc7d2a54662f18ee4ca3b5c576ab00155a456ad512",
                },
            },
        },
        macosx = {
            source = "https://github.com/pocket-id/pocket-id/releases/download/v${version}/pocket-id_darwin_${arch_alias}",
            ["latest"] = { ref = "2.19.3" },
            ["2.19.3"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e1fd0f327c38be65d6ed1339322032419db183c730df00b9ad964237d15b2736",
                    aarch64 = "c611591e4ad4bace49437cc882eda9b284a07bc92d25e8cc21e73bef547b4b79",
                },
            },
        },
        windows = {
            source = "https://github.com/pocket-id/pocket-id/releases/download/v${version}/pocket-id_windows_${arch_alias}.exe",
            ["latest"] = { ref = "2.19.3" },
            ["2.19.3"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "714e2d66cd483b2c643784b3a3c2dfee2d26bfdb8fd8bbc75b1d61d4e29a43e1",
                    aarch64 = "374a7f9f084d13e19c9f6db4d0b2ea56d8d218113ec8e683b142056f1b4a4d26",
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

local function executable_name()
    if os.getenv("OS") == "Windows_NT" then
        return "pocket-id.exe"
    end
    return "pocket-id"
end

function installed()
    return payload.present({ executable_name() })
end

function install()
    local source = pkginfo.install_file()
    if not source or source == "" or not os.isfile(source) then
        error("pocket-id: downloaded standalone executable is missing")
    end

    local dir = pkginfo.install_dir()
    local executable = executable_name()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(source, dir .. "/" .. executable)

    if os.getenv("OS") ~= "Windows_NT" then
        system.exec(string.format('chmod +x "%s"', dir .. "/" .. executable))
    end

    return payload.require({ executable })
end

function config()
    xvm.add("pocket-id", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("pocket-id")
    return true
end
