-- D2: text-to-diagram compiler. All six upstream v0.10.0 tarballs contain
-- d2-v0.10.0/{bin/d2[.exe],LICENSE.txt,THIRD_PARTY_NOTICES.txt,man/d2.1}.
-- SHA256SUMS and GitHub asset digests agree with every downloaded archive.
-- Linux binaries are static Go ELFs. Default fonts and layout engines are
-- embedded: plain D2 -> SVG needs neither a browser nor system font installs.
-- Upstream install/uninstall scripts are retained as documentation, never run.
package = {
    spec = "2",
    name = "d2",
    description = "A diagram scripting language that turns text into diagrams",
    homepage = "https://d2lang.com/",
    authors = {"D2 contributors"},
    maintainers = {"https://github.com/d2lang/d2/graphs/contributors"},
    licenses = {"MPL-2.0"},
    repo = "https://github.com/d2lang/d2",
    docs = "https://d2lang.com/tour/intro/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "graphics", "cli"},
    keywords = {"d2", "diagram", "svg", "graph", "documentation"},
    programs = {"d2"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/d2lang/d2/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/d2lang/d2/releases/download/${tag}/d2-${tag}-linux-amd64.tar.gz",
                        aarch64 = "https://github.com/d2lang/d2/releases/download/${tag}/d2-${tag}-linux-arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/d2lang/d2/releases/download/${tag}/d2-${tag}-macos-amd64.tar.gz",
                        aarch64 = "https://github.com/d2lang/d2/releases/download/${tag}/d2-${tag}-macos-arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/d2lang/d2/releases/download/${tag}/d2-${tag}-windows-amd64.tar.gz",
                        aarch64 = "https://github.com/d2lang/d2/releases/download/${tag}/d2-${tag}-windows-arm64.tar.gz",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/d2
                GLOBAL = "https://github.com/d2lang/d2/releases/download/v${version}/d2-v${version}-linux-${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/d2/releases/download/${version}/d2-v${version}-linux-${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "0.10.1" },
            ["0.10.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "8d0431301a1c2cccb73e4895dc8144113b37fdc56d00c7666f6177b9ec90cd9a",
                    aarch64 = "65e7b3a287fc97a49ffe3dc7762a570db978024127b1cd257f8f17f48c76f3df",
                },
                revision = 1,
            },
            ["0.10.1"] = {
                arch_alias = {
                    x86_64 = "amd64",
                    aarch64 = "arm64",
                },
                sha256 = {
                    x86_64 = "4a1660ec19c85ff359e7345524f4707bd9884fd891daeea656f5ff8640956403",
                    aarch64 = "028c6712ea58c40a909b448f1bbfa9fead88a07f16480bee3f6ed6db53ce2c8e",
                },
            },
        },
        macosx = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/d2
                GLOBAL = "https://github.com/d2lang/d2/releases/download/v${version}/d2-v${version}-macos-${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/d2/releases/download/${version}/d2-v${version}-macos-${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "0.10.1" },
            ["0.10.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "5e5411a7ccb7e16d1625a287ae462f41f9108e9c5d200e16029adabcc3406c02",
                    aarch64 = "69dd590f9723d85013f3af23a014acd73cd86ebe3bac665fed7add1c5c457c09",
                },
                revision = 1,
            },
            ["0.10.1"] = {
                arch_alias = {
                    x86_64 = "amd64",
                    aarch64 = "arm64",
                },
                sha256 = {
                    x86_64 = "7a99bf82b7a98560236c5d0893edaf6117895d902d35d30749d5da53dcd019f5",
                    aarch64 = "2584f207ac2d8ccd8fb5caee1312e4dd88c8d4d00102641e3be144c9cd211bbe",
                },
            },
        },
        windows = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/d2
                GLOBAL = "https://github.com/d2lang/d2/releases/download/v${version}/d2-v${version}-windows-${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/d2/releases/download/${version}/d2-v${version}-windows-${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "0.10.1" },
            ["0.10.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "cf82cb391dc88acd670efe41f468a6807b01296906f1f92ec6c9c1c6da797435",
                    aarch64 = "d4d992af47246b3d3c893a9027c5042006ad4814bf8cf60d7e4cc2b425b070ec",
                },
                revision = 1,
            },
            ["0.10.1"] = {
                arch_alias = {
                    x86_64 = "amd64",
                    aarch64 = "arm64",
                },
                sha256 = {
                    x86_64 = "4a5e0b0bae2214e431291c338c652b2fab4f0e943223faefc781161ac1903854",
                    aarch64 = "ce21ea13c5ce0acf34052028bada9dcdb8c1e8b94e9e6d8c6670ae6c785e516b",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files(executable)
    return { "bin/" .. executable, "LICENSE.txt", "THIRD_PARTY_NOTICES.txt", "man/d2.1" }
end

function installed()
    return payload.present(required_files("d2"))
        or payload.present(required_files("d2.exe"))
end

function install()
    payload.unpack({ extracted = "d2-v" .. pkginfo.version() })
    local windows = tostring(pkginfo.install_file()):find("-windows-", 1, true)
    return payload.require(required_files(windows and "d2.exe" or "d2"))
end

function config()
    xvm.add("d2", { bindir = pkginfo.install_dir() .. "/bin" })
    return true
end

function uninstall()
    xvm.remove("d2")
    return true
end
