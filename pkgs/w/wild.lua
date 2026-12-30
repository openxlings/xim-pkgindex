-- wild: a very fast linker for Linux and WebAssembly (wild-linker/wild).
--
-- Official prebuilt tarballs verified against wild-linker/wild release 0.11.0
-- (note: release tag has no `v` prefix):
--   * linux/x86_64:  wild-linker-0.11.0-x86_64-unknown-linux-musl.tar.gz
--                    static-pie musl ELF (no PT_INTERP, no DT_NEEDED)
--   * linux/aarch64: wild-linker-0.11.0-aarch64-unknown-linux-musl.tar.gz
--                    static-pie musl ELF (no PT_INTERP, no DT_NEEDED)
--   * macosx / windows omitted: upstream publishes Linux binaries only.
--   * riscv64gc omitted: not tested on an x86_64/aarch64 runner.
package = {
    spec = "2",

    name = "wild",
    namespace = "wild-linker",
    description = "A very fast linker for Linux and WebAssembly",
    homepage = "https://github.com/wild-linker/wild",
    authors = {"David Lattimore"},
    maintainers = {"wild-linker"},
    licenses = {"Apache-2.0", "MIT"},
    repo = "https://github.com/wild-linker/wild",
    docs = "https://github.com/wild-linker/wild#readme",
    ci = { mirror = true },

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"linker", "compiler", "toolchain", "cli", "dev"},
    keywords = {"wild", "linker", "ld", "elf", "rust"},

    programs = {"wild"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/wild-linker/wild/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/wild-linker/wild/releases/download/${tag}/wild-linker-${version}-x86_64-unknown-linux-musl.tar.gz",
                            aarch64 = "https://github.com/wild-linker/wild/releases/download/${tag}/wild-linker-${version}-aarch64-unknown-linux-musl.tar.gz",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/wild-linker/wild/releases/download/${version}/wild-linker-${version}-${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.11.0" },
            ["0.11.0"] = {
                arch_alias = {
                    x86_64 = "x86_64-unknown-linux-musl",
                    aarch64 = "aarch64-unknown-linux-musl",
                },
                sha256 = {
                    x86_64 = "71abbcb7264a31571f3eeb1b7342b0dd6e0ddbcaf280bcfe7e427c0a2bead79f",
                    aarch64 = "4b3696f6b030a03d4e903abe267c2c858b22d03df53998d96d4a166a074dede5",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")

function installed()
    return os.isfile(pkginfo.install_dir() .. "/wild")
end

function install()
    local src = pkginfo.install_file():replace(".tar.gz", "")
    local dir = pkginfo.install_dir()

    os.tryrm(dir)
    os.mv(src, dir)

    if not os.isfile(dir .. "/wild") then
        error("wild: payload is missing wild binary")
    end
    return true
end

function config()
    xvm.add("wild", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("wild")
    return true
end
