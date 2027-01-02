-- libokrt, the C and C++ standard library of openkal's images, for programs that run: one image for each
-- architecture, lib/<arch>/libokrt.okso, which the programs, libraries and plugins of a process share. Nothing the
-- file offers is removed or changed, so a program built with any release runs with every later one
-- (https://github.com/openkal-org/libokrt/blob/main/docs/abi.md) and a dependent states a lower bound alone. What
-- builds images takes libokrt-dev.
--
-- One archive serves every system. The package is the run-time family `openkal-<arch>' of a home, which has its
-- directory at <home>/abi/openkal-<arch>; a program's own lib/<arch> links there (docs/specs/xpackage-v2.md,
-- "Run-time families"), so an update of this package is an update of every program that uses it.
package = {
    spec = "2",
    name = "libokrt",
    description = "The C and C++ standard library of openkal images, shared by the programs, libraries and plugins of a process",

    authors = {"mcpplibs"},
    maintainers = {"https://github.com/openkal-org/libokrt/graphs/contributors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/openkal-org/libokrt",
    docs = "https://github.com/openkal-org/libokrt#readme",
    homepage = "https://github.com/openkal-org/libokrt",
    type = "package",
    status = "stable",
    categories = {"openkal", "library", "runtime"},
    keywords = {"openkal", "ok-image", "libc", "libc++", "runtime"},
    archs = {"aarch64", "x86_64"},

    xpm = {
        -- The library of openkal's images, the same on every system that starts or builds them.
        openkal = {
            exports = { runtime = { abi = "openkal-${arch}", libdirs = { "lib/${arch}" } } },
            ["latest"] = { ref = "1.0.7" },
            ["1.0.7"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/libokrt/releases/download/1.0.7/libokrt-1.0.7.tar.gz",
                    CN = "https://gitcode.com/xlings-res-3/libokrt/releases/download/1.0.7/libokrt-1.0.7.tar.gz",
                },
                sha256 = {
                    ["aarch64"] = "e22d36cad8df45a94c99d741f649de3e12dd93ca2ae459bbc8088ea4d8813ac6",
                    ["x86_64"] = "e22d36cad8df45a94c99d741f649de3e12dd93ca2ae459bbc8088ea4d8813ac6",
                },
            },
            ["1.0.6"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/libokrt/releases/download/1.0.6/libokrt-1.0.6.tar.gz",
                    CN = "https://gitcode.com/xlings-res-3/libokrt/releases/download/1.0.6/libokrt-1.0.6.tar.gz",
                },
                sha256 = {
                    ["aarch64"] = "4ce3bc98175cbdb740797439d7ca8dd921677f232a4b8c96110ebd9f24b7573f",
                    ["x86_64"] = "4ce3bc98175cbdb740797439d7ca8dd921677f232a4b8c96110ebd9f24b7573f",
                },
            },
            ["1.0.5"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/libokrt/releases/download/1.0.5/libokrt-1.0.5.tar.gz",
                    CN = "https://gitcode.com/xlings-res-3/libokrt/releases/download/1.0.5/libokrt-1.0.5.tar.gz",
                },
                sha256 = {
                    ["aarch64"] = "5484eb9376a2e43a6a55766025971c97aa8708235272ecfd9ce9353d7760e919",
                    ["x86_64"] = "5484eb9376a2e43a6a55766025971c97aa8708235272ecfd9ce9353d7760e919",
                },
            },
            ["1.0.4"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/libokrt/releases/download/1.0.4/libokrt-1.0.4.tar.gz",
                    CN = "https://gitcode.com/xlings-res-3/libokrt/releases/download/1.0.4/libokrt-1.0.4.tar.gz",
                },
                sha256 = {
                    ["aarch64"] = "05ae46e9715818599be6f8c8a4ad42ea5afdd3707dcaeeec292ce9fdde46f1a2",
                    ["x86_64"] = "05ae46e9715818599be6f8c8a4ad42ea5afdd3707dcaeeec292ce9fdde46f1a2",
                },
            },
            ["1.0.3"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/libokrt/releases/download/1.0.3/libokrt-1.0.3.tar.gz",
                    CN = "https://gitcode.com/xlings-res-3/libokrt/releases/download/1.0.3/libokrt-1.0.3.tar.gz",
                },
                sha256 = {
                    ["aarch64"] = "089fa830f18c56f54cc9f51179af8453f202a7a950bbc24a8255f2e790c8b386",
                    ["x86_64"] = "089fa830f18c56f54cc9f51179af8453f202a7a950bbc24a8255f2e790c8b386",
                },
            },
            ["1.0.2"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/libokrt/releases/download/1.0.2/libokrt-1.0.2.tar.gz",
                    CN = "https://gitcode.com/xlings-res-3/libokrt/releases/download/1.0.2/libokrt-1.0.2.tar.gz",
                },
                sha256 = {
                    ["aarch64"] = "234cae80c8ac55e9c41877f86fb43fedc4160ac896f0e168a9c715dc9992c90c",
                    ["x86_64"] = "234cae80c8ac55e9c41877f86fb43fedc4160ac896f0e168a9c715dc9992c90c",
                },
            },
            ["1.0.1"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/libokrt/releases/download/1.0.1/libokrt-1.0.1.tar.gz",
                    CN = "https://gitcode.com/xlings-res-3/libokrt/releases/download/1.0.1/libokrt-1.0.1.tar.gz",
                },
                sha256 = {
                    ["aarch64"] = "f0b2c20b084e255cad2a0ec1c9192b1444012d2b597e4b55cb2ae9b0f70e1e15",
                    ["x86_64"] = "f0b2c20b084e255cad2a0ec1c9192b1444012d2b597e4b55cb2ae9b0f70e1e15",
                },
            },
            ["1.0.0"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/libokrt/releases/download/1.0.0/libokrt-1.0.0.tar.gz",
                    CN = "https://gitcode.com/xlings-res-3/libokrt/releases/download/1.0.0/libokrt-1.0.0.tar.gz",
                },
                sha256 = {
                    ["aarch64"] = "49d8fbcfa6fbec017d22e199dbfcfc80c7e3c14cadb262cb324fbedbdc4891af",
                    ["x86_64"] = "49d8fbcfa6fbec017d22e199dbfcfc80c7e3c14cadb262cb324fbedbdc4891af",
                },
            },
        },
        linux = { inherits = "openkal" },
        macosx = { inherits = "openkal" },
        windows = { inherits = "openkal" },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.path")
import("xim.libxpkg.xvm")

function install()
    -- The archive's one directory, libokrt-<version>, is the package.
    local top = path.join(path.directory(pkginfo.install_file()), "libokrt-" .. pkginfo.version())
    if not os.isdir(top) then return false end
    os.tryrm(pkginfo.install_dir())
    os.mv(top, pkginfo.install_dir())
    return os.isdir(path.join(pkginfo.install_dir(), "lib"))
end

function config()
    -- The package holds no program: its root is a group and puts no command into an environment.
    xvm.add("libokrt", { type = "group" })
    return true
end

function uninstall()
    xvm.remove("libokrt")
    return true
end
