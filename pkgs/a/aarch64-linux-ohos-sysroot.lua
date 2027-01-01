package = {
    spec = "3",
    homepage = "https://www.openharmony.cn/",

    name = "aarch64-linux-ohos-sysroot",
    description = "OpenHarmony's SDK of 6.0 (API 20) for aarch64: the C library, the system's interfaces as link stubs and the compiler run-time, for compiling and linking",

    maintainers = {"https://github.com/xlings-res/aarch64-linux-ohos-sysroot"},
    licenses = {"Apache-2.0", "MIT", "Apache-2.0 WITH LLVM-exception"},
    repo = "https://gitcode.com/openharmony",
    docs = "https://github.com/mcpp-community/mcpp-platforms",

    type = "package",
    -- Host arches, not target ones: the payload is target code and one archive serves every host.
    archs = {"x86_64", "aarch64"},
    status = "dev",
    categories = {"library", "sysroot", "libc"},
    keywords = {"openharmony", "harmonyos", "ohos", "sysroot", "sdk", "cross"},

    -- No programs: a sysroot, not a tool.
    xvm_enable = true,

    -- The native part of the SDK the project releases (ohos-sdk-windows_linux-public.tar.gz of 6.0), unmodified:
    -- sysroot/usr, the SDK's unwinder and its compiler run-time, in the layout of a base package of mcpp, whose manifest
    -- is `mcpp.toml` at the root. Made by tools/res/ohos/sysroot.py (docs/11-official-resources.md). The C++ library is
    -- not in it: the SDK's ships no module sources, and a platform package names one built from source. The version is
    -- the SDK's.
    xpm = {
        linux = {
            -- Target libraries, which no host loads: exported to no consumer.
            exports = { runtime = { libdirs = {} } },
            strip = 1,
            ["latest"] = { ref = "6.0.0.47" },
            ["6.0.0.47"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/aarch64-linux-ohos-sysroot/releases/download/6.0.0.47/aarch64-linux-ohos-sysroot-6.0.0.47.tar.xz",
                    CN     = "https://gitcode.com/xlings-res-3/aarch64-linux-ohos-sysroot/releases/download/6.0.0.47/aarch64-linux-ohos-sysroot-6.0.0.47.tar.xz",
                },
                sha256 = { x86_64 = "6eacf94a3e10579c65845cd38ab4c93c159617489993dbb2bff970d48a79a69e", aarch64 = "6eacf94a3e10579c65845cd38ab4c93c159617489993dbb2bff970d48a79a69e" },
            },
        },
        macosx = {
            -- Target libraries, which no host loads: exported to no consumer.
            exports = { runtime = { libdirs = {} } },
            strip = 1,
            ["latest"] = { ref = "6.0.0.47" },
            ["6.0.0.47"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/aarch64-linux-ohos-sysroot/releases/download/6.0.0.47/aarch64-linux-ohos-sysroot-6.0.0.47.tar.xz",
                    CN     = "https://gitcode.com/xlings-res-3/aarch64-linux-ohos-sysroot/releases/download/6.0.0.47/aarch64-linux-ohos-sysroot-6.0.0.47.tar.xz",
                },
                sha256 = "6eacf94a3e10579c65845cd38ab4c93c159617489993dbb2bff970d48a79a69e",
            },
        },
        windows = {
            -- Target libraries, which no host loads: exported to no consumer.
            exports = { runtime = { libdirs = {} } },
            strip = 1,
            ["latest"] = { ref = "6.0.0.47" },
            ["6.0.0.47"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/aarch64-linux-ohos-sysroot/releases/download/6.0.0.47/aarch64-linux-ohos-sysroot-6.0.0.47.tar.xz",
                    CN     = "https://gitcode.com/xlings-res-3/aarch64-linux-ohos-sysroot/releases/download/6.0.0.47/aarch64-linux-ohos-sysroot-6.0.0.47.tar.xz",
                },
                sha256 = { x86_64 = "6eacf94a3e10579c65845cd38ab4c93c159617489993dbb2bff970d48a79a69e", aarch64 = "6eacf94a3e10579c65845cd38ab4c93c159617489993dbb2bff970d48a79a69e" },
            },
        },
    },
}

import("xim.libxpkg.xvm")

-- The package's name only. These are headers and libraries of the target: published into the environment they would
-- shadow the host's C library. A consumer names this directory.
function config()
    xvm.add(package.name)
    return true
end

function uninstall()
    xvm.remove(package.name)
    return true
end
