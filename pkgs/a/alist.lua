package = {
    spec = "2",
    name = "alist",
    description = "A file list and WebDAV server for multiple storage backends",
    homepage = "https://alistgo.com/",
    repo = "https://github.com/AlistGo/alist",
    docs = "https://alistgo.com/",
    maintainers = {"AlistGo"},
    licenses = {"AGPL-3.0"},

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"file-management", "network", "server"},
    keywords = {"alist", "file-list", "webdav", "cloud-storage"},
    programs = {"alist"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/AlistGo/alist/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/AlistGo/alist/releases/download/${tag}/alist-linux-musl-amd64.tar.gz",
                            aarch64 = "https://github.com/AlistGo/alist/releases/download/${tag}/alist-linux-musl-arm64.tar.gz",
                        },
                    },
                    required = true,
                },
            },
        },
    },

    -- These musl builds are statically linked, so they need no host libc or
    -- other runtime libraries. Release archives contain only the alist binary.
    xpm = {
        source = "https://github.com/AlistGo/alist/releases/download/v${version}/alist-linux-musl-${arch_alias}.tar.gz",
        linux = {
            ["latest"] = { ref = "3.66.0" },
            ["3.66.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "dfdd7be485963261b1edf445361977e626f23cb2ace12281fe50a0070fa22149",
                    aarch64 = "2a562a2d0b4349d4999574ee77bd71ffdac37de70b94c227a1582b02e0d916b3",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")

function installed()
    return os.isfile(pkginfo.install_dir() .. "/alist")
end

function install()
    local archive = pkginfo.install_file()
    local extracted = archive:gsub("%.tar%.gz$", "")
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    os.mkdir(dir)
    assert(os.isfile(extracted .. "/alist"), "alist: archive is missing the executable")
    os.mv(extracted .. "/alist", dir .. "/alist")
    os.tryrm(extracted)
    assert(os.isfile(dir .. "/alist"), "alist: executable is missing after installation")
    return true
end

function config()
    local dir = pkginfo.install_dir()
    assert(os.isfile(dir .. "/alist"), "alist: executable is missing from " .. dir)
    xvm.add("alist", { bindir = dir })
    return true
end

function uninstall()
    xvm.remove("alist")
    return true
end
