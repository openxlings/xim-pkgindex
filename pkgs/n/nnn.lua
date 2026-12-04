package = {
    spec = "2",
    name = "nnn",
    description = "A lightweight terminal file manager and file picker",
    type = "package",
    licenses = { "BSD-2-Clause" },
    repo = "https://github.com/jarun/nnn",
    homepage = "https://github.com/jarun/nnn",
    docs = "https://github.com/jarun/nnn/wiki",
    archs = { "x86_64" },
    status = "stable",
    categories = { "tools", "cli" },
    keywords = { "file-manager", "terminal", "picker" },
    programs = { "nnn" },
    xvm_enable = true,
    xpm = {
        source = "https://github.com/jarun/nnn/releases/download/v${version}/nnn-musl-static-${version}.x86_64.tar.gz",
        linux = {
            ["latest"] = { ref = "5.3" },
            ["5.3"] = {
                sha256 = {
                    x86_64 = "ba36a4013f6bea3150e27c6ecfd550ce77abb6c90d6aa376466ec60d17ac3345",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")

function installed()
    return os.isfile(pkginfo.install_dir() .. "/nnn")
end

function install()
    os.mv("nnn-musl-static", pkginfo.install_dir() .. "/nnn")
    return installed()
end

function config()
    xvm.add("nnn")
    return true
end

function uninstall()
    xvm.remove("nnn")
    return true
end