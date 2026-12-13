package = {
    spec = "3",
    homepage = "https://github.com/westes/flex",
    name = "flex",
    description = "flex — the fast lexical analyser generator: it turns a regular-expression description into a C scanner",
    maintainers = {"The Flex Project"},
    licenses = {"BSD-2-Clause"},
    repo = "https://github.com/westes/flex",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"build-tool", "parser-generator"},
    keywords = {"flex", "lex", "scanner", "lexer", "generator"},
    xvm_enable = true,
    programs = { "flex" },

    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/flex/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            aarch64 = "https://github.com/xlings-res/flex/releases/download/${version}/flex-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://github.com/xlings-res/flex/releases/download/${version}/flex-${version}-linux-x86_64.tar.gz",
                        },
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            aarch64 = "https://gitcode.com/xlings-res-1/flex/releases/download/${version}/flex-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://gitcode.com/xlings-res-1/flex/releases/download/${version}/flex-${version}-linux-x86_64.tar.gz",
                        },
                    },
                    required = true,
                },
            },
            verify = "sha256-sidecar",
        },
    },

    xpm = {
        linux = {
            strip = 1,
            -- Built by the resource factory from upstream's release tarball (the digest in
            -- tools/res/inputs.txt), as the first tier of the graphics stack
            -- (tools/res/graphics/tiers.sh TH), in a container pinned by digest.
            -- flex processes its skeletons with m4 (configured with `M4=m4`, looked up on PATH), and needs libc.so.6 only.
            deps = {
                runtime = { "xim:glibc", "xim:m4" },
                build = { "xim:patchelf@0.18.0" },
            },
            ["latest"] = { ref = "2.7.18" },
            ["2.7.18"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/flex/releases/download/2.7.18/flex-2.7.18-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res-1/flex/releases/download/2.7.18/flex-2.7.18-linux-x86_64.tar.gz",
                    },
                    sha256 = "1c5c82bc0733d14606d8bd0cd5f7febb651272027502f9e77450383cdc4fffe2",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/flex/releases/download/2.7.18/flex-2.7.18-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res-1/flex/releases/download/2.7.18/flex-2.7.18-linux-aarch64.tar.gz",
                    },
                    sha256 = "7f0f6613eeb18dbd5b6e67a3599c11cc4cd4ac7f723b7e6bbdd9145831ade9b7",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.fs")
import("xim.libxpkg.path")
import("xim.pkgindex.sysroot")
import("xim.pkgindex.selfcontain")

local programs = { "flex" }

function install()
    local dir = pkginfo.install_dir()

    -- The payload was built against the index's glibc: stamp its own dependency
    -- closure on its programs and libraries, so they resolve from xlings
    -- payloads and not from the host's ld.so.cache (pkgs/z/zstd.lua).
    selfcontain.seal(dir, { "lib", "bin" })

    return true
end

function config()
    local dir = pkginfo.install_dir()
    local bindir = path.join(dir, "bin")
    local binding = package.name .. "@" .. pkginfo.version()

    -- The anchor entry (named after the package itself) carries no
    -- `binding`: a node cannot bind to itself. The others bind to it.
    for _, prog in ipairs(programs) do
        if prog == package.name then
            xvm.add(prog, { bindir = bindir })
        else
            xvm.add(prog, { bindir = bindir, binding = binding })
        end
    end

    return true
end

function uninstall()
    for _, prog in ipairs(programs) do
        xvm.remove(prog)
    end
    return true
end
