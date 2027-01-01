-- libokrt-dev, the C and C++ standard library of openkal's images for builds: headers, module sources, and the
-- library as an archive (lib/<target>/libokrt.a) and as an image (libokrt.okso). It is a base package of
-- mcpp (SPEC-002 §2.5): openkal-platform names the exact version its images are built with, and mcpp takes the
-- layers it supplies from the mcpp.toml within. A program that runs needs libokrt, not this.
--
-- One archive serves every system and holds every architecture: nothing in it runs on the building machine.
package = {
    spec = "2",
    name = "libokrt-dev",
    description = "The C and C++ standard library of openkal images, for builds: headers, modules, and the library for each architecture",

    authors = {"mcpplibs"},
    maintainers = {"https://github.com/openkal-org/libokrt/graphs/contributors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/openkal-org/libokrt",
    docs = "https://github.com/openkal-org/libokrt#readme",
    homepage = "https://github.com/openkal-org/libokrt",
    type = "package",
    status = "stable",
    categories = {"openkal", "library", "development"},
    keywords = {"openkal", "ok-image", "libc", "libc++", "sysroot"},
    archs = {"aarch64", "x86_64"},

    xpm = {
        linux = {
            ["latest"] = { ref = "1.0.4" },
            ["1.0.4"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/libokrt/releases/download/1.0.4/libokrt-dev-1.0.4.tar.gz",
                    CN = "https://gitcode.com/xlings-res-3/libokrt/releases/download/1.0.4/libokrt-dev-1.0.4.tar.gz",
                },
                sha256 = {
                    ["aarch64"] = "0000000000000000000000000000000000000000000000000000000000000000",
                    ["x86_64"] = "0000000000000000000000000000000000000000000000000000000000000000",
                },
            },
            ["1.0.3"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/libokrt/releases/download/1.0.3/libokrt-dev-1.0.3.tar.gz",
                    CN = "https://gitcode.com/xlings-res-3/libokrt/releases/download/1.0.3/libokrt-dev-1.0.3.tar.gz",
                },
                sha256 = {
                    ["aarch64"] = "713dba1f2c96051ab8d1d61cdadc0aa78f6c58091f72e2f6e2e0eb9a2cb1050b",
                    ["x86_64"] = "713dba1f2c96051ab8d1d61cdadc0aa78f6c58091f72e2f6e2e0eb9a2cb1050b",
                },
            },
            ["1.0.2"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/libokrt/releases/download/1.0.2/libokrt-dev-1.0.2.tar.gz",
                    CN = "https://gitcode.com/xlings-res-3/libokrt/releases/download/1.0.2/libokrt-dev-1.0.2.tar.gz",
                },
                sha256 = {
                    ["aarch64"] = "f96d464df85712922ca6e189d966553e0903e47a9d5b8ac4b9fbc5b5227afe77",
                    ["x86_64"] = "f96d464df85712922ca6e189d966553e0903e47a9d5b8ac4b9fbc5b5227afe77",
                },
            },
            ["1.0.1"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/libokrt/releases/download/1.0.1/libokrt-dev-1.0.1.tar.gz",
                    CN = "https://gitcode.com/xlings-res-3/libokrt/releases/download/1.0.1/libokrt-dev-1.0.1.tar.gz",
                },
                sha256 = {
                    ["aarch64"] = "2cf16235d05936dde079c36807f820d49965cc5f720e53350f73d68eef06aecd",
                    ["x86_64"] = "2cf16235d05936dde079c36807f820d49965cc5f720e53350f73d68eef06aecd",
                },
            },
            ["1.0.0"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/libokrt/releases/download/1.0.0/libokrt-dev-1.0.0.tar.gz",
                    CN = "https://gitcode.com/xlings-res-3/libokrt/releases/download/1.0.0/libokrt-dev-1.0.0.tar.gz",
                },
                sha256 = {
                    ["aarch64"] = "59735561d29570c911b5e72e263b93be53e6d205fecf157d4aea9a1f6f8d7e97",
                    ["x86_64"] = "59735561d29570c911b5e72e263b93be53e6d205fecf157d4aea9a1f6f8d7e97",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "1.0.4" },
            ["1.0.4"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/libokrt/releases/download/1.0.4/libokrt-dev-1.0.4.tar.gz",
                    CN = "https://gitcode.com/xlings-res-3/libokrt/releases/download/1.0.4/libokrt-dev-1.0.4.tar.gz",
                },
                sha256 = "0000000000000000000000000000000000000000000000000000000000000000",
            },
            ["1.0.3"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/libokrt/releases/download/1.0.3/libokrt-dev-1.0.3.tar.gz",
                    CN = "https://gitcode.com/xlings-res-3/libokrt/releases/download/1.0.3/libokrt-dev-1.0.3.tar.gz",
                },
                sha256 = "713dba1f2c96051ab8d1d61cdadc0aa78f6c58091f72e2f6e2e0eb9a2cb1050b",
            },
            ["1.0.2"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/libokrt/releases/download/1.0.2/libokrt-dev-1.0.2.tar.gz",
                    CN = "https://gitcode.com/xlings-res-3/libokrt/releases/download/1.0.2/libokrt-dev-1.0.2.tar.gz",
                },
                sha256 = "f96d464df85712922ca6e189d966553e0903e47a9d5b8ac4b9fbc5b5227afe77",
            },
            ["1.0.1"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/libokrt/releases/download/1.0.1/libokrt-dev-1.0.1.tar.gz",
                    CN = "https://gitcode.com/xlings-res-3/libokrt/releases/download/1.0.1/libokrt-dev-1.0.1.tar.gz",
                },
                sha256 = "2cf16235d05936dde079c36807f820d49965cc5f720e53350f73d68eef06aecd",
            },
            ["1.0.0"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/libokrt/releases/download/1.0.0/libokrt-dev-1.0.0.tar.gz",
                    CN = "https://gitcode.com/xlings-res-3/libokrt/releases/download/1.0.0/libokrt-dev-1.0.0.tar.gz",
                },
                sha256 = "59735561d29570c911b5e72e263b93be53e6d205fecf157d4aea9a1f6f8d7e97",
            },
        },
        windows = {
            ["latest"] = { ref = "1.0.4" },
            ["1.0.4"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/libokrt/releases/download/1.0.4/libokrt-dev-1.0.4.tar.gz",
                    CN = "https://gitcode.com/xlings-res-3/libokrt/releases/download/1.0.4/libokrt-dev-1.0.4.tar.gz",
                },
                sha256 = "0000000000000000000000000000000000000000000000000000000000000000",
            },
            ["1.0.3"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/libokrt/releases/download/1.0.3/libokrt-dev-1.0.3.tar.gz",
                    CN = "https://gitcode.com/xlings-res-3/libokrt/releases/download/1.0.3/libokrt-dev-1.0.3.tar.gz",
                },
                sha256 = "713dba1f2c96051ab8d1d61cdadc0aa78f6c58091f72e2f6e2e0eb9a2cb1050b",
            },
            ["1.0.2"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/libokrt/releases/download/1.0.2/libokrt-dev-1.0.2.tar.gz",
                    CN = "https://gitcode.com/xlings-res-3/libokrt/releases/download/1.0.2/libokrt-dev-1.0.2.tar.gz",
                },
                sha256 = "f96d464df85712922ca6e189d966553e0903e47a9d5b8ac4b9fbc5b5227afe77",
            },
            ["1.0.1"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/libokrt/releases/download/1.0.1/libokrt-dev-1.0.1.tar.gz",
                    CN = "https://gitcode.com/xlings-res-3/libokrt/releases/download/1.0.1/libokrt-dev-1.0.1.tar.gz",
                },
                sha256 = "2cf16235d05936dde079c36807f820d49965cc5f720e53350f73d68eef06aecd",
            },
            ["1.0.0"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/libokrt/releases/download/1.0.0/libokrt-dev-1.0.0.tar.gz",
                    CN = "https://gitcode.com/xlings-res-3/libokrt/releases/download/1.0.0/libokrt-dev-1.0.0.tar.gz",
                },
                sha256 = "59735561d29570c911b5e72e263b93be53e6d205fecf157d4aea9a1f6f8d7e97",
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.path")
import("xim.libxpkg.xvm")

function install()
    -- The archive's one directory, libokrt-dev-<version>, is the package.
    local top = path.join(path.directory(pkginfo.install_file()), "libokrt-dev-" .. pkginfo.version())
    if not os.isdir(top) then return false end
    os.tryrm(pkginfo.install_dir())
    os.mv(top, pkginfo.install_dir())
    return os.isfile(path.join(pkginfo.install_dir(), "mcpp.toml"))
end

function config()
    -- The package holds no program: its root is a group and puts no command into an environment.
    xvm.add("libokrt-dev", { type = "group" })
    return true
end

function uninstall()
    xvm.remove("libokrt-dev")
    return true
end
