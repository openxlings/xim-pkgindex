package = {
    spec = "3",
    homepage = "https://www.gnu.org/software/gperf/",
    name = "gperf",
    description = "GNU gperf — the perfect hash function generator: it turns a set of keywords into a C or C++ lookup function",
    maintainers = {"The Gperf authors"},
    licenses = {"GPL-3.0-or-later"},
    repo = "https://git.savannah.gnu.org/cgit/gperf.git",
    docs = "https://www.gnu.org/software/gperf/manual/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"build-tool", "gnu", "generator"},
    keywords = {"gperf", "hash", "gnu", "generator"},
    xvm_enable = true,
    programs = { "gperf" },

    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/gperf/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            aarch64 = "https://github.com/xlings-res/gperf/releases/download/${version}/gperf-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://github.com/xlings-res/gperf/releases/download/${version}/gperf-${version}-linux-x86_64.tar.gz",
                        },
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            aarch64 = "https://gitcode.com/xlings-res-1/gperf/releases/download/${version}/gperf-${version}-linux-aarch64.tar.gz",
                            x86_64 = "https://gitcode.com/xlings-res-1/gperf/releases/download/${version}/gperf-${version}-linux-x86_64.tar.gz",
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
            -- gperf is a C++ program: it needs libc.so.6, libstdc++.so.6 and libgcc_s.so.1, which gcc-runtime provides.
            deps = {
                runtime = { "xim:glibc", "xim:gcc-runtime" },
                build = { "xim:patchelf@0.18.0" },
            },
            ["latest"] = { ref = "3.3" },
            ["3.3"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/gperf/releases/download/3.3/gperf-3.3-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res-1/gperf/releases/download/3.3/gperf-3.3-linux-x86_64.tar.gz",
                    },
                    sha256 = "d4bb3ea8a1199989652b8c56c26744b4190361bc3e99d16f36d0e241a55e43c1",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/gperf/releases/download/3.3/gperf-3.3-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res-1/gperf/releases/download/3.3/gperf-3.3-linux-aarch64.tar.gz",
                    },
                    sha256 = "8aad8766f280607ea4c7ffb736dbe8b69a7b8c157421e0a97836e850e58d52b0",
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

local programs = { "gperf" }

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
