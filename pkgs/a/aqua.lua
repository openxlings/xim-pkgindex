-- Only the standalone aqua CLI is installed; no registries or managed tools are bootstrapped.
package = {
    spec = "2",
    name = "aqua",
    description = "Declarative CLI version manager with project-local tool configuration",
    homepage = "https://aquaproj.github.io/",
    authors = {"Shunsuke Suzuki"},
    licenses = {"MIT"},
    repo = "https://github.com/aquaproj/aqua",
    docs = "https://aquaproj.github.io/docs/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"development", "tools"},
    keywords = {"aqua", "cli", "version-manager", "declarative"},
    programs = {"aqua"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/aquaproj/aqua/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/aquaproj/aqua/releases/download/${tag}/aqua_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/aquaproj/aqua/releases/download/${tag}/aqua_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/aquaproj/aqua/releases/download/${tag}/aqua_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/aquaproj/aqua/releases/download/${tag}/aqua_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/aquaproj/aqua/releases/download/${tag}/aqua_windows_amd64.zip",
                        aarch64 = "https://github.com/aquaproj/aqua/releases/download/${tag}/aqua_windows_arm64.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/aquaproj/aqua/releases/download/v${version}/aqua_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.66.1" },
            ["2.66.1"] = { arch_alias = { x86_64 = "amd64", aarch64 = "arm64" }, sha256 = {
                x86_64 = "1cd648c1835dcdfc60d935a169993f55551cfb948a0f5a442af5b51f2a28a8d1",
                aarch64 = "27e964a036e5dde6cd31ee1d9b8e3f4244a0834877e492efb80a0aca0a9ac055",
            } },
        },
        macosx = {
            source = "https://github.com/aquaproj/aqua/releases/download/v${version}/aqua_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.66.1" },
            ["2.66.1"] = { arch_alias = { x86_64 = "amd64", aarch64 = "arm64" }, sha256 = {
                x86_64 = "c8fd624c6abfd7cb3ef5bbcd4e2e8e9c051d20bc6331892439e0089d14845636",
                aarch64 = "04f1cbd44817eab77c0645bd618d56be1c3787e74f28c35d7473b980b31a66fc",
            } },
        },
        windows = {
            source = "https://github.com/aquaproj/aqua/releases/download/v${version}/aqua_windows_${arch_alias}.zip",
            ["latest"] = { ref = "2.66.1" },
            ["2.66.1"] = { arch_alias = { x86_64 = "amd64", aarch64 = "arm64" }, sha256 = {
                x86_64 = "01cc31aac9245f9b90000fc82332497162a2182515a4c616a67d5def594ca8e0",
                aarch64 = "94bdbe1d095c1cd8414e7c7e5d1233856bee9cfa1858b6023769bc2adfe4d6a1",
            } },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files(exe)
    return { exe, "LICENSE", "README.md", "third_party_licenses/github.com/aquaproj/aqua/v2/LICENSE" }
end

function installed()
    return payload.present(required_files("aqua")) or payload.present(required_files("aqua.exe"))
end

function install()
    local archive = pkginfo.install_file()
    local windows = archive:match("%.zip$") ~= nil
    if windows then
        payload.unpack{}
    else
        os.tryrm(pkginfo.install_dir())
        fs.mkdir_p(pkginfo.install_dir())
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, pkginfo.install_dir()))
    end
    payload.require(required_files(windows and "aqua.exe" or "aqua"))
    return true
end

function config()
    xvm.add("aqua", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("aqua")
    return true
end
