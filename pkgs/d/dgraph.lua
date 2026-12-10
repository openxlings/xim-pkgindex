-- Official release archives contain only the `dgraph` executable at archive
-- root. Release sidecars hash the extracted executable; xpm checksums are the
-- GitHub API's SHA-256 digests of the complete archive assets.
-- Linux x86_64: DT_NEEDED libc.so.6, maximum GLIBC_2.34; jemalloc is
-- linked into the executable. Use the index's maintained glibc runtime.
package = {
    spec = "2",
    name = "dgraph",
    description = "Distributed graph database with GraphQL and DQL interfaces",
    type = "package",
    homepage = "https://dgraph.io",
    repo = "https://github.com/dgraph-io/dgraph",
    docs = "https://docs.dgraph.io",
    licenses = { "Apache-2.0" },
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "database" },
    keywords = { "graph", "graphql", "dql", "database" },
    programs = { "dgraph" },
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/dgraph-io/dgraph/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/dgraph-io/dgraph/releases/download/${tag}/dgraph-linux-amd64.tar.gz",
                        aarch64 = "https://github.com/dgraph-io/dgraph/releases/download/${tag}/dgraph-linux-arm64.tar.gz",
                    },
                } },
            },
        },
    },

    xpm = {
        source = "https://github.com/dgraph-io/dgraph/releases/download/v${version}/dgraph-linux-${arch_alias}.tar.gz",
        linux = {
            deps = { runtime = { "xim:glibc@>=2.39" } },
            ["latest"] = { ref = "25.5.1" },
            ["25.5.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "f3e7c9d696a35ca2fe7dc4d7cab632f6aa139481abf6cea1e7c6f0b8a3cfd485",
                    aarch64 = "a8fd96cc152a7ababd1e5e378dd3d658c715631adac37c2f5dfa94b070ae3ea3",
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
    return payload.present({ "dgraph" })
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    local parent = archive:match("^(.*)/[^/]+$") or "."
    os.tryrm(dir)
    fs.mkdir_p(dir)
    -- The tarball contains only dgraph, without a wrapper directory.
    if os.isfile(archive) then
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
    else
        os.mv(parent .. "/dgraph", dir .. "/dgraph")
    end
    payload.require({ "dgraph" })
    return true
end

function config()
    xvm.add("dgraph", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("dgraph")
    return true
end
