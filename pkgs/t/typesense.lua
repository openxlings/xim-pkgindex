-- Verified upstream v30.2 Linux and macOS binary archives; macOS requires Ventura 13+.
-- Linux v26+ requires Ubuntu 20+ or a recent kernel per upstream documentation.
-- SHA256 values were computed from the exact archives served by dl.typesense.org.
package = {
    spec = "2",
    name = "typesense",
    description = "Open-source search engine server",
    homepage = "https://typesense.org",
    authors = {"Typesense"},
    licenses = {"GPL-3.0"},
    repo = "https://github.com/typesense/typesense",
    docs = "https://typesense.org/docs/guide/install-typesense.html",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"search", "database", "server", "tools"},
    keywords = {"typesense", "search", "database", "server"},
    programs = {"typesense-server"},
    xvm_enable = true,

    xpm = {
        source = "https://dl.typesense.org/releases/${version}/typesense-server-${version}-${arch_alias}.tar.gz",
        linux = {
            ["latest"] = { ref = "30.2" },
            ["30.2"] = {
                arch_alias = {
                    x86_64 = "linux-amd64",
                    aarch64 = "linux-arm64",
                },
                sha256 = {
                    x86_64 = "cd791605e7c6cc7be457794f534cd4b9f9d361781adb10e40020efc22840ebc3",
                    aarch64 = "a9b9d6e2927c863900306290e8532c17f66bdff34ef2ad043b24ed4ccec8a6bc",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "30.2" },
            ["30.2"] = {
                arch_alias = {
                    x86_64 = "darwin-amd64",
                    aarch64 = "darwin-arm64",
                },
                sha256 = {
                    x86_64 = "6aa4d2d85838e03fdde9dcef4bf1584a46fc1840a215e5cbed288b63365eae75",
                    aarch64 = "7d8d6d0c33930ad20ea23dd184250547b16615944be891b2078e8a075152fa7e",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

function installed()
    return payload.present({"typesense-server"})
end

function install()
    local install_dir = pkginfo.install_dir()
    os.tryrm(install_dir)
    fs.mkdir_p(install_dir)
    shell.exec({"tar", "-xzf", pkginfo.install_file(), "-C", install_dir, "typesense-server"})
    return payload.require({"typesense-server"})
end

function config()
    xvm.add("typesense-server")
    return true
end

function uninstall()
    xvm.remove("typesense-server")
    return true
end
