-- Official OpenBao release archives contain the bao CLI, not an openbao binary.
package = {
    spec = "2",
    name = "openbao",
    description = "Open-source secrets management, encryption, and identity-based access tool",
    homepage = "https://openbao.org",
    authors = {"OpenBao Authors"},
    licenses = {"MPL-2.0"},
    repo = "https://github.com/openbao/openbao",
    docs = "https://openbao.org/docs/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"security", "devops", "tools"},
    keywords = {"openbao", "bao", "secrets", "encryption", "identity"},
    programs = {"bao"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/openbao/openbao/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/openbao/openbao/releases/download/${tag}/openbao_${version}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/openbao/openbao/releases/download/${tag}/openbao_${version}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/openbao/openbao/releases/download/${tag}/openbao_${version}_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/openbao/openbao/releases/download/${tag}/openbao_${version}_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/openbao/openbao/releases/download/${tag}/openbao_${version}_windows_amd64.zip",
                        aarch64 = "https://github.com/openbao/openbao/releases/download/${tag}/openbao_${version}_windows_arm64.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        source = "https://github.com/openbao/openbao/releases/download/v${version}/openbao_${version}_${os}_${arch_alias}.${ext}",
        linux = {
            ["latest"] = { ref = "2.7.3" },
            ["2.7.3"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "131df9a21cf3dd2dff47107110b369c9974cbdaa482bcbc723b81b3403c68ecd",
                    aarch64 = "b505b07af4206fdf0e81b747fcb7e9e63f2c2b05e26ead973cce62d0ed07d0e0",
                },
            },
        },
        macosx = {
            source = "https://github.com/openbao/openbao/releases/download/v${version}/openbao_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.7.3" },
            ["2.7.3"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "fff61d45dd5ca7bbae8668fc07e9d6c7a6662e94e5cdf729b798a8cfcb3a8196",
                    aarch64 = "1189f85499b36c0134e8e6bf0bffe71dfe1b085ab5d223324a5bccc2a59d62f7",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "2.7.3" },
            ["2.7.3"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "969e4872b21eeee7c9b4cd312e77027e624528ca7bc9dc2361311b97e34e6e90",
                    aarch64 = "c4fbcec2c4b58281a42cadd541d11c42c797da58df5c9a53ba48507827e78221",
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
    return payload.present({ "bao" }) or payload.present({ "bao.exe" })
end

function install()
    local archive = pkginfo.install_file()
    local dir = pkginfo.install_dir()
    local is_windows = archive:match("%.zip$") ~= nil
    local exe = is_windows and "bao.exe" or "bao"

    -- These are flat archives; never move the shared extraction directory.
    if is_windows then
        payload.unpack{}
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
        system.exec(string.format('chmod +x "%s/bao"', dir))
    end
    payload.require({ exe })
    return true
end

function config()
    xvm.add("bao", { bindir = pkginfo.install_dir() })
    xvm.add(package.name, { type = "group" })
    return true
end

function uninstall()
    xvm.remove("bao")
    xvm.remove(package.name)
    return true
end
