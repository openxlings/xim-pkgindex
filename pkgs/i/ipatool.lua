package = {
    spec = "2",
    name = "ipatool",
    description = "Search the App Store and download iOS and macOS app packages",
    homepage = "https://github.com/majd/ipatool",
    authors = {"Majd Alfhaily"},
    licenses = {"MIT"},
    repo = "https://github.com/majd/ipatool",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "cli"},
    keywords = {"apple", "app-store", "ipa", "ios", "macos"},
    programs = {"ipatool"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/majd/ipatool/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/majd/ipatool/releases/download/${tag}/ipatool-${version}-linux-amd64.tar.gz",
                        aarch64 = "https://github.com/majd/ipatool/releases/download/${tag}/ipatool-${version}-linux-arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/majd/ipatool/releases/download/${tag}/ipatool-${version}-macos-amd64.tar.gz",
                        aarch64 = "https://github.com/majd/ipatool/releases/download/${tag}/ipatool-${version}-macos-arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/majd/ipatool/releases/download/${tag}/ipatool-${version}-windows-amd64.tar.gz",
                        aarch64 = "https://github.com/majd/ipatool/releases/download/${tag}/ipatool-${version}-windows-arm64.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/majd/ipatool/releases/download/v${version}/ipatool-${version}-linux-${arch_alias}.tar.gz",
            deps = {
                runtime = {"xim:glibc"},
                build = {"xim:patchelf@0.19.3"},
            },
            ["latest"] = { ref = "2.8.1" },
            ["2.8.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "c5a7d35d98a0ac41fbb9d21c19437c3e6006c6e32556f484d09ed26872f9c283",
                    aarch64 = "64dc6311acbd92f8165fe382ee86852f520b23355dae65933cb0f60177357116",
                },
            },
        },
        macosx = {
            source = "https://github.com/majd/ipatool/releases/download/v${version}/ipatool-${version}-macos-${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.8.1" },
            ["2.8.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "8d1d93c1f72724cec01e72dab30ecb8eb3faf4c783f71d2310c2db3c7976efbb",
                    aarch64 = "3ad673375ea6bc479df0340df03950c3f6669ab554466b05e4bb99b3369d0dd2",
                },
            },
        },
        windows = {
            source = "https://github.com/majd/ipatool/releases/download/v${version}/ipatool-${version}-windows-${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.8.1" },
            ["2.8.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "a8ccd8075bc083f99caa49976997860ba5e0e3e8f76b450360cd805262542e97",
                    aarch64 = "60cce6a66d7ad5f3bf2e301a8fc8b8dc74a406d5bcc15496398a8f997854fcad",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

function installed()
    return payload.present({"ipatool"}) or payload.present({"ipatool.exe"})
end

function install()
    -- Every upstream tarball contains bin/ipatool-<version>-<os>-<arch>[.exe].
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local stem = archive:match("([^/]+)%.tar%.gz$")
    local suffix = stem:find("-windows-", 1, true) and ".exe" or ""
    payload.unpack({ extracted = "bin" })
    os.mv(pkginfo.install_dir() .. "/" .. stem .. suffix,
          pkginfo.install_dir() .. "/ipatool" .. suffix)
    return payload.require({"ipatool" .. suffix})
end

function config()
    xvm.add("ipatool", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("ipatool")
    return true
end
