-- hdc: OpenHarmony's device bridge, which installs applications on a phone or an emulator, moves files and opens a shell
-- there. The program and the library beside it of the SDK the project releases (6.0, API 20), unmodified; made by
-- tools/res/ohos/hdc.py. The SDK has none for Linux on ARM64.
package = {
    spec = "3",
    homepage = "https://gitcode.com/openharmony/developtools_hdc",
    name = "hdc",
    description = "OpenHarmony's device bridge: installs applications on a phone or an emulator, moves files and opens a shell there",
    maintainers = {"https://github.com/xlings-res/hdc"},
    licenses = {"Apache-2.0", "LGPL-2.1-or-later"},
    repo = "https://gitcode.com/openharmony/developtools_hdc",
    docs = "https://gitcode.com/openharmony/developtools_hdc",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "dev",
    categories = {"tool", "openharmony"},
    keywords = {"openharmony", "harmonyos", "ohos", "hdc", "device", "debug"},
    programs = {"hdc"},
    xvm_enable = true,

    xpm = {
        linux = {
            strip = 1,
            deps = { runtime = { "xim:glibc@>=2.28", "xim:gcc-runtime@>=11" } },
            ["latest"] = { ref = "6.0.0.47" },
            ["6.0.0.47"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/hdc/releases/download/6.0.0.47/hdc-6.0.0.47-linux-x86_64.tar.xz",
                    CN     = "https://gitcode.com/xlings-res-1/hdc/releases/download/6.0.0.47/hdc-6.0.0.47-linux-x86_64.tar.xz",
                },
                sha256 = { x86_64 = "70d26557dcf10b0e031d852a733eaacc1e88a117075900ebb1fd09458390da83" },
            },
        },
        macosx = {
            strip = 1,
            ["latest"] = { ref = "6.0.0.47" },
            ["6.0.0.47"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/hdc/releases/download/6.0.0.47/hdc-6.0.0.47-macos-${arch}.tar.xz",
                    CN     = "https://gitcode.com/xlings-res-1/hdc/releases/download/6.0.0.47/hdc-6.0.0.47-macos-${arch}.tar.xz",
                },
                sha256 = { x86_64 = "86a8c48240bafa36cfc3e9463a1138be25a79e7fe4f10d19f9d0358beb25a0b5", aarch64 = "af413b4bda2229d48b60ff28db90d570ff7d6bad553e1bd27d4e2db72ba119cb" },
            },
        },
        windows = {
            strip = 1,
            ["latest"] = { ref = "6.0.0.47" },
            ["6.0.0.47"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/hdc/releases/download/6.0.0.47/hdc-6.0.0.47-windows-x86_64.zip",
                    CN     = "https://gitcode.com/xlings-res-1/hdc/releases/download/6.0.0.47/hdc-6.0.0.47-windows-x86_64.zip",
                },
                sha256 = { x86_64 = "55b833b3f7a7888727a3e41feb8f9c55db60ba969361f63934f80b157431b098" },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.elfpatch")
import("xim.libxpkg.fs")
import("xim.libxpkg.path")

function install()
    local dir = pkginfo.install_dir()
    if pkginfo.platform() == "linux" then
        -- glibc's loader, the libraries of its dependencies, and the one beside the program.
        elfpatch.set({ interp_from = "linux-x86_64-glibc", extra_rpath = { dir } })
    end
    return fs.is_file(path.join(dir, pkginfo.platform() == "windows" and "hdc.exe" or "hdc"))
end

function config()
    xvm.add("hdc", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("hdc")
    return true
end
