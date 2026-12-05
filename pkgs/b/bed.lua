package = {
    spec = "2",
    name = "bed",
    description = "Portable terminal binary editor with Vim-like key bindings",
    homepage = "https://github.com/itchyny/bed",
    repo = "https://github.com/itchyny/bed",
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "editor"},
    keywords = {"bed", "binary", "hex", "editor", "terminal"},
    programs = {"bed"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/itchyny/bed/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/itchyny/bed/releases/download/${tag}/bed_${tag}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/itchyny/bed/releases/download/${tag}/bed_${tag}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/itchyny/bed/releases/download/${tag}/bed_${tag}_darwin_amd64.zip",
                        aarch64 = "https://github.com/itchyny/bed/releases/download/${tag}/bed_${tag}_darwin_arm64.zip",
                    },
                    windows = {
                        x86_64 = "https://github.com/itchyny/bed/releases/download/${tag}/bed_${tag}_windows_amd64.zip",
                        aarch64 = "https://github.com/itchyny/bed/releases/download/${tag}/bed_${tag}_windows_arm64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/itchyny/bed/releases/download/v${version}/bed_v${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.2.9" },
            ["0.2.9"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "d4e0e5265678a23d367a9eb96d9ed10f8517c39c62296d6266601aaa94aea7e3",
                    aarch64 = "b319d87ca33eddb9784cac16e60c8c1c7e049a56ae786084d634fb6d54904420",
                },
            },
        },
        macosx = {
            source = "https://github.com/itchyny/bed/releases/download/v${version}/bed_v${version}_darwin_${arch_alias}.zip",
            ["latest"] = { ref = "0.2.9" },
            ["0.2.9"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "372b5ff0f4e94c4cfab2021256152c368b96d04fd26dce19b7cb8ffc5d890b5e",
                    aarch64 = "58a77717bde7c0ccc764ec4067cce8e8715c7bcd5c902b5f058b70d9e6c1904c",
                },
            },
        },
        windows = {
            source = "https://github.com/itchyny/bed/releases/download/v${version}/bed_v${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "0.2.9" },
            ["0.2.9"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "545ab8c7614f4a6c1d89a6597464ad8da92c2bdbdecf21e1522f61bd8580cb2e",
                    aarch64 = "524d9d50dba5d85d7edf60938fb46e83d6e90e6e1b0951e057dea0f5b51d7b8a",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

function installed()
    return payload.present({"bed", "LICENSE"})
        or payload.present({"bed.exe", "LICENSE"})
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local stem = archive:match("([^/]+)$"):gsub("%.tar%.gz$", ""):gsub("%.zip$", "")
    local executable = stem:find("_windows_", 1, true) and "bed.exe" or "bed"
    payload.unpack{ extracted = stem, strip = 1 }
    payload.require({executable, "LICENSE"})
    return true
end

function config()
    xvm.add("bed", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("bed")
    return true
end