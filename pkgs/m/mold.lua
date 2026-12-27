-- mold: a modern high-speed linker rewritten in Rust (rui314/mold).
--
-- Official prebuilt tarballs verified against rui314/mold release v3.1.0:
--   * linux/x86_64:  mold-3.1.0-x86_64-linux.tar.gz
--                    (Note: upstream's *-linux-musl tarball is dynamically
--                    linked against /lib/ld-musl-x86_64.so.1 and libgcc_s.so.1,
--                    not static, so it cannot run on glibc hosts without musl.)
--                    dynamically linked ELF, INTERP /lib64/ld-linux-x86-64.so.2,
--                    NEEDED: libgcc_s.so.1, librt.so.1, libpthread.so.0,
--                            libdl.so.2, libc.so.6, ld-linux-x86-64.so.2
--                    -> declares xim:glibc and xim:gcc-runtime on linux
--   * linux/aarch64: mold-3.1.0-aarch64-linux.tar.gz
--                    NEEDED: libgcc_s.so.1, libpthread.so.0, libdl.so.2, libc.so.6
--                    -> declares xim:glibc and xim:gcc-runtime on linux
--   * macosx/aarch64: mold-3.1.0-arm64-macos.tar.gz (arm64 Mach-O)
--                    (macosx/x86_64 omitted: upstream publishes no x86_64 macOS tarball)
--   * windows/x86_64 omitted for now: archive layout and CRT DLL closure were
--                    not verified on a Windows runner.
package = {
    spec = "2",

    name = "mold",
    namespace = "rui314",
    description = "A modern high-speed linker",
    homepage = "https://github.com/rui314/mold",
    authors = {"Rui Ueyama"},
    maintainers = {"rui314"},
    licenses = {"MIT"},
    repo = "https://github.com/rui314/mold",
    docs = "https://github.com/rui314/mold#readme",
    ci = { mirror = true },

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"linker", "compiler", "toolchain", "cli", "dev"},
    keywords = {"mold", "linker", "ld", "elf", "mach-o", "rust"},

    programs = {"mold", "ld.mold"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/rui314/mold/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/rui314/mold/releases/download/${tag}/mold-${version}-x86_64-linux.tar.gz",
                            aarch64 = "https://github.com/rui314/mold/releases/download/${tag}/mold-${version}-aarch64-linux.tar.gz",
                        },
                        macosx = {
                            aarch64 = "https://github.com/rui314/mold/releases/download/${tag}/mold-${version}-arm64-macos.tar.gz",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            deps = {
                runtime = { "xim:glibc@>=2.39", "xim:gcc-runtime@15.1.0" },
            },
            source = "https://github.com/rui314/mold/releases/download/v${version}/mold-${version}-${arch_alias}-linux.tar.gz",
            ["latest"] = { ref = "3.1.0" },
            ["3.1.0"] = {
                arch_alias = {
                    x86_64 = "x86_64",
                    aarch64 = "aarch64",
                },
                sha256 = {
                    x86_64 = "9254744b9abdc64614d3a1fdd9b651344f5e41d2519e1a17dc41ff65a37bd76d",
                    aarch64 = "0d909d590c4e4bdba49722cf7a6c5afabc1475823d27e5af677eb58bb8f4118e",
                },
            },
        },
        macosx = {
            source = "https://github.com/rui314/mold/releases/download/v${version}/mold-${version}-arm64-macos.tar.gz",
            ["latest"] = { ref = "3.1.0" },
            ["3.1.0"] = {
                sha256 = {
                    aarch64 = "32602187f7f472116b528c996ff0f2b6ec86c0f63f2fc0aeb166e5006ac4ba30",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")

local function _bindir()
    return pkginfo.install_dir() .. "/bin"
end

function installed()
    return os.isfile(_bindir() .. "/mold") and os.isfile(_bindir() .. "/ld.mold")
end

function install()
    local src = pkginfo.install_file():replace(".tar.gz", "")
    local dir = pkginfo.install_dir()

    os.tryrm(dir)
    os.mv(src, dir)

    if not os.isfile(dir .. "/bin/mold") then
        error("mold: payload is missing bin/mold")
    end
    if not os.isfile(dir .. "/bin/ld.mold") then
        error("mold: payload is missing bin/ld.mold")
    end
    return true
end

function config()
    local bindir = _bindir()
    xvm.add("mold", { bindir = bindir })
    xvm.add("ld.mold", { bindir = bindir })
    return true
end

function uninstall()
    xvm.remove("mold")
    xvm.remove("ld.mold")
    return true
end
