-- paddle-inference — Paddle Inference, the official CPU C++ SDK from
-- PaddlePaddle (the Linux x86_64 gcc8.2 / avx / MKL build).
--
-- mcpp-index's compat.paddle-inference binds this payload. The layout is the
-- SDK's own (paddle/, third_party/).
--
-- install() does what the SDK needs to load: libstdc++, libgcc_s and libgomp of
-- the declared xim:gcc-runtime and the libc compatibility stubs glibc 2.34
-- merged into libc are linked into paddle/lib, the bundled mklml, oneDNN,
-- OpenVINO and oneTBB libraries are copied there, and every library gets
-- $ORIGIN as its search path, so one directory resolves the whole closure.
-- paddle_api.h gains the <cstdint> include GCC 13 requires.
package = {
    spec = "2",
    name = "paddle-inference",
    description = "Paddle Inference CPU C++ SDK (official Linux x86_64 build)",
    homepage = "https://www.paddlepaddle.org.cn/inference/master/index.html",
    repo = "https://github.com/PaddlePaddle/Paddle",
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64"},
    status = "stable",
    categories = {"lib", "ml"},
    keywords = {"paddle", "inference"},
    xpm = {
        linux = {
            deps = {
                runtime = { "xim:gcc-runtime@15.1.0", "xim:glibc@2.44.3" },
                build = { "xim:patchelf@0.19.3" },
            },
            exports = { runtime = { libdirs = { "paddle/lib" } } },
            ["latest"] = { ref = "3.3.1" },
            ["3.3.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://paddle-inference-lib.bj.bcebos.com/3.3.1/cxx_c/Linux/CPU/gcc8.2_avx_mkl/paddle_inference.tgz",
                        CN = "https://gitcode.com/mcpp-res/paddle-inference/releases/download/3.3.1/paddle-inference-3.3.1.tgz",
                    },
                    sha256 = "f5e7fbced025ebb26d724f5a342526e5ea90af81c8200ad174ea65d1ab842b56",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.log")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.libxpkg.elfpatch")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

local function link(source, target)
    if not os.isfile(source) then
        log.error("paddle-inference: missing declared runtime file %s", source)
        return false
    end
    shell.exec({ "ln", "-sfn", source, target })
    return true
end

function install()
    if not payload.unpack{ extracted = "paddle_inference" } then return false end
    local dir = pkginfo.install_dir()

    -- GCC 13+ requires explicit <cstdint> for uint64_t in paddle_api.h.
    local api_h = path.join(dir, "paddle", "include", "paddle_api.h")
    if not os.isfile(api_h) then
        log.error("paddle-inference: the payload has no paddle/include/paddle_api.h")
        return false
    end
    local content = io.readfile(api_h)
    if content and not content:find("#include <cstdint>", 1, true) then
        content = content:gsub('#include "paddle_tensor%.h"', '#include "paddle_tensor.h"\n#include <cstdint>', 1)
        io.writefile(api_h, content)
    end

    local lib = path.join(dir, "paddle", "lib")
    local runtime = pkginfo.dep_install_dir("xim:gcc-runtime", "15.1.0")
    local libc = pkginfo.dep_install_dir("xim:glibc", "2.44.3")
    if not runtime or not libc then
        log.error("paddle-inference: the declared gcc-runtime or glibc payload is unavailable")
        return false
    end
    -- The automatic ELF pass after install() would replace the $ORIGIN search
    -- path written below with the loader closure.
    if type(elfpatch.skip) == "function" then elfpatch.skip() end
    for _, name in ipairs({ "libstdc++.so.6", "libgcc_s.so.1", "libgomp.so.1" }) do
        if not link(path.join(runtime, "lib64", name), path.join(lib, name)) then return false end
    end
    shell.exec({ "ln", "-sfn", "libstdc++.so.6", path.join(lib, "libstdc++.so") })
    for _, name in ipairs({ "libdl.so.2", "librt.so.1", "libpthread.so.0" }) do
        if not link(path.join(libc, "lib64", name), path.join(lib, name)) then return false end
    end

    -- One directory for every shared library, so $ORIGIN resolves each edge.
    local third_party = path.join(dir, "third_party", "install")
    for _, sub in ipairs({ "mklml/lib", "onednn/lib", "openvino/intel64", "tbb/lib" }) do
        local from = path.join(third_party, sub)
        if os.isdir(from) then
            system.exec("cp -a " .. shell.quote(from) .. "/lib*.so* " .. shell.quote(lib) .. "/ 2>/dev/null || true")
        end
    end
    shell.exec({ "ln", "-sfn", "libdnnl.so.3", path.join(lib, "libdnnl.so") })

    local dep = pkginfo.build_dep("patchelf")
    local patchelf = dep and path.join(dep.path, "bin", "patchelf")
    if not patchelf or not os.isfile(patchelf) then
        log.error("paddle-inference: the declared patchelf@0.19.3 is unavailable")
        return false
    end
    system.exec("for f in " .. shell.quote(lib) .. "/*.so*; do [ -f \"$f\" ] && [ ! -L \"$f\" ] && "
        .. shell.quote(patchelf) .. " --set-rpath '$ORIGIN' \"$f\" 2>/dev/null || true; done")
    return os.isfile(path.join(lib, "libpaddle_inference.so"))
end

function config()
    xvm.add(package.name, { type = "group" })
    return true
end

function uninstall()
    xvm.remove(package.name)
    return true
end
