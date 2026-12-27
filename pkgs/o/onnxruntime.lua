-- onnxruntime — ONNX Runtime, the official CPU C/C++ SDK from microsoft's
-- releases: include/ and lib/ as upstream lays them out.
--
-- mcpp-index's compat.onnxruntime binds this payload.
--
-- On Linux libonnxruntime.so carries RUNPATH=$ORIGIN, so an executable's
-- search path cannot supply its libstdc++: install() links the declared
-- xim:gcc-runtime libraries into lib/, with the libc compatibility stubs
-- glibc 2.34 merged into libc. libc, libm and the loader are not copied.
package = {
    spec = "2",
    name = "onnxruntime",
    description = "ONNX Runtime CPU SDK (official C/C++ headers and shared library)",
    homepage = "https://onnxruntime.ai",
    repo = "https://github.com/microsoft/onnxruntime",
    licenses = {"MIT"},
    type = "package",
    archs = {"aarch64", "x86_64"},
    status = "stable",
    categories = {"lib", "ml"},
    keywords = {"onnx", "inference"},
    xpm = {
        linux = {
            deps = { runtime = { "xim:gcc-runtime@15.1.0", "xim:glibc@2.44.3" } },
            exports = { runtime = { libdirs = { "lib" } } },
            ["latest"] = { ref = "1.25.1" },
            ["1.25.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/microsoft/onnxruntime/releases/download/v1.25.1/onnxruntime-linux-x64-1.25.1.tgz",
                        CN = "https://gitcode.com/mcpp-res/onnxruntime-cpu-sdk/releases/download/1.25.1/onnxruntime-linux-x64-1.25.1.tgz",
                    },
                    sha256 = "eb566a49cfc49ef0642f809b69340b5bb656c7c4905ba873526d226f2c005816",
                },
            },
        },
        macosx = {
            exports = { runtime = { libdirs = { "lib" } } },
            ["latest"] = { ref = "1.25.1" },
            ["1.25.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/microsoft/onnxruntime/releases/download/v1.25.1/onnxruntime-osx-arm64-1.25.1.tgz",
                        CN = "https://gitcode.com/mcpp-res/onnxruntime-cpu-sdk/releases/download/1.25.1/onnxruntime-osx-arm64-1.25.1.tgz",
                    },
                    sha256 = "18987ec3187b5f29ba798109750f6135060560ad4e0a52678fcc753ee8fb3091",
                },
            },
        },
        windows = {
            exports = { runtime = { libdirs = { "lib" } } },
            ["latest"] = { ref = "1.25.1" },
            ["1.25.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/microsoft/onnxruntime/releases/download/v1.25.1/onnxruntime-win-x64-1.25.1.zip",
                        CN = "https://gitcode.com/mcpp-res/onnxruntime-cpu-sdk/releases/download/1.25.1/onnxruntime-win-x64-1.25.1.zip",
                    },
                    sha256 = "33f2e8a63774811f99a5fc224cac32f4eed8c27643d46c6cc685319fa8f18019",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.log")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

local function link(source, target)
    if not os.isfile(source) then
        log.error("onnxruntime: missing declared runtime file %s", source)
        return false
    end
    shell.exec({ "ln", "-sfn", source, target })
    return true
end

function install()
    local v = pkginfo.version()
    local ok = payload.unpack{
        extracted = { "onnxruntime-linux-x64-" .. v, "onnxruntime-osx-arm64-" .. v, "onnxruntime-win-x64-" .. v },
        strip = 1,
    }
    if not ok then return false end
    local dir = pkginfo.install_dir()
    if not os.isfile(path.join(dir, "include", "onnxruntime_c_api.h")) then
        log.error("onnxruntime: the payload has no include/onnxruntime_c_api.h")
        return false
    end
    if os.host() ~= "linux" then return true end

    local lib = path.join(dir, "lib")
    local runtime = pkginfo.dep_install_dir("xim:gcc-runtime", "15.1.0")
    local libc = pkginfo.dep_install_dir("xim:glibc", "2.44.3")
    if not runtime or not libc then
        log.error("onnxruntime: the declared gcc-runtime or glibc payload is unavailable")
        return false
    end
    for _, name in ipairs({ "libstdc++.so.6", "libgcc_s.so.1" }) do
        if not link(path.join(runtime, "lib64", name), path.join(lib, name)) then return false end
    end
    -- Link this shared libstdc++ before the driver's implicit static one, so
    -- GCC consumers load one implementation.
    shell.exec({ "ln", "-sfn", "libstdc++.so.6", path.join(lib, "libstdc++.so") })
    for _, name in ipairs({ "libdl.so.2", "librt.so.1", "libpthread.so.0" }) do
        if not link(path.join(libc, "lib64", name), path.join(lib, name)) then return false end
    end
    return true
end

function config()
    xvm.add(package.name, { type = "group" })
    return true
end

function uninstall()
    xvm.remove(package.name)
    return true
end
