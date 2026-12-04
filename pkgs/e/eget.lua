package = {
    spec = "2",
    name = "eget",
    description = "Easily install prebuilt binaries from GitHub releases",
    homepage = "https://github.com/zyedidia/eget",
    repo = "https://github.com/zyedidia/eget",
    docs = "https://github.com/zyedidia/eget/blob/master/README.md",
    maintainers = {"zyedidia"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "github", "cli"},
    keywords = {"eget", "github", "release", "binary", "download"},
    programs = {"eget"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/zyedidia/eget/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/zyedidia/eget/releases/download/v${version}/eget-${version}-linux_amd64.tar.gz",
                            aarch64 = "https://github.com/zyedidia/eget/releases/download/v${version}/eget-${version}-linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/zyedidia/eget/releases/download/v${version}/eget-${version}-darwin_amd64.tar.gz",
                            aarch64 = "https://github.com/zyedidia/eget/releases/download/v${version}/eget-${version}-darwin_arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/zyedidia/eget/releases/download/v${version}/eget-${version}-windows_amd64.zip",
                        },
                    },
                    required = true,
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/zyedidia/eget/releases/download/v${version}/eget-${version}-linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.3.4" },
            ["1.3.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "c6b3da99e494e14a9f8c2877f9eb5891d573a95f436ecba7013cfb7d0992abf5",
                    aarch64 = "2258d8e52a1906e5ac5c32d940b5ff2807ab93873827e4cbe9e959f5ebf16188",
                },
            },
        },
        macosx = {
            source = "https://github.com/zyedidia/eget/releases/download/v${version}/eget-${version}-darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.3.4" },
            ["1.3.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "fbe88d010145f04ada708d81c4ce264ae1bd89d17ae779b816e6dabff787df08",
                    aarch64 = "47398a317d75b0eae103a9ff9be86729295f659b3ab9bbe2cabc7c48ef35a0c6",
                },
            },
        },
        windows = {
            source = "https://github.com/zyedidia/eget/releases/download/v${version}/eget-${version}-windows_${arch_alias}.zip",
            ["latest"] = { ref = "1.3.4" },
            ["1.3.4"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "27ffb63d5e2e17a829653a4c65a9412fe45fae2be56478167e3b89aaa8ffe899",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

function installed()
    return payload.present({ "eget" }) or payload.present({ "eget.exe" })
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then
        error("eget: install_file is empty")
    end

    local normalized = archive:gsub("\\", "/")
    local filename = normalized:match("([^/]+)$")
    local extracted = filename:gsub("%.tar%.gz$", ""):gsub("%.zip$", "")
    local executable = normalized:match("%.zip$") and "eget.exe" or "eget"

    payload.unpack{ extracted = extracted, strip = 1 }
    payload.require({ executable })
    return true
end

function config()
    xvm.add("eget", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("eget")
    return true
end
