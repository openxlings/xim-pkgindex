-- openkal-devkit, what it takes to write, build, run and pack a C++23 program (`import std`) for openkal: one list,
-- the same on every system and on a system that starts images itself. The package holds no files. Each tool stays a
-- package of its own, with its own versions and updates, and a system takes it from its own platform table where it
-- has one and the image where it does not.
--
-- The list, and why:
--   llvm, okld, okprof   the compiler, the linker and bundler of images, and the profiler
--   libokrt-dev          the C and C++ standard library of images, for builds
--   mcpp                 the build tool, which also packs
--   busybox              a shell and the common commands
--   curl, git            fetching, and version control
--   vim                  an editor
--   ca-certificates      the roots HTTPS is checked against
--   terminfo             what the terminal the shell and the editor draw on is described by
--
-- The compiler, the linker and bundler, the library and mcpp are stated at one version each, because they fit together:
-- the openkal platform that this mcpp has built in names the releases its images are built with, and asks for these and no
-- others. They are raised together. The other tools are each system's newest.
package = {
    spec = "2",
    name = "openkal-devkit",
    description = "What it takes to write, build, run and pack a C++23 program for openkal, as one list of packages",

    authors = {"mcpplibs"},
    maintainers = {"https://github.com/openxlings/xim-pkgindex/graphs/contributors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/openxlings/xim-pkgindex",
    docs = "https://github.com/openxlings/xim-pkgindex/blob/main/docs/14-openkal-programs.md",
    homepage = "https://github.com/openxlings/xim-pkgindex",

    type = "package",
    archs = {"x86_64", "arm64", "aarch64"},
    status = "dev",
    categories = {"openkal", "development", "meta"},
    keywords = {"openkal", "devkit", "development", "c++", "mcpp", "offline", "meta"},

    xpm = {
        openkal = {
            deps = {
                runtime = {
                    "xim:llvm@23.1.3",
                    "xim:okld@0.10.10",
                    "xim:okprof@0.10.10",
                    "xim:libokrt-dev@1.0.5",
                    "xim:mcpp@2027.1.2.1",
                    "xim:busybox",
                    "xim:curl",
                    "xim:git",
                    "xim:vim",
                    "xim:ca-certificates",
                    "xim:terminfo",
                },
            },
            ["latest"] = { ref = "2027.1.2.1" },
            ["2027.1.2.1"] = { },
            ["2027.1.2"] = { },
        },
        linux = { inherits = "openkal" },
        macosx = { inherits = "openkal" },
        windows = { inherits = "openkal" },
    },
}

import("xim.libxpkg.xvm")

-- No payload: the package is its dependencies.
function install()
    return true
end

function config()
    -- A group: a name the home knows it has, with no command of its own.
    xvm.add(package.name, { type = "group" })
    return true
end

function uninstall()
    xvm.remove(package.name)
    return true
end
