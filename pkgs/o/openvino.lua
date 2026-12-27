-- openvino — OpenVINO, Intel's inference runtime: the official C/C++ toolkit
-- archive of openvinotoolkit/openvino, as released (runtime/, docs/, samples/).
--
-- mcpp-index's compat.openvino binds this payload.
--
-- The binaries carry Intel's OpenVINO Distribution License
-- (docs/licensing/EULA.txt); the headers are Apache-2.0.
--
-- Linux: the libraries need libc (xim:glibc) and take libstdc++ and libgcc_s
-- from the program that loads them (xim:gcc-runtime provides them). install()
-- puts the bundled oneTBB beside libopenvino and gives every library an
-- $ORIGIN DT_RPATH, so one directory resolves the closure.
--
-- Host: libOpenCL.so.1 and libze_loader.so.1, because the GPU and NPU plugins
-- drive the machine's own accelerator drivers. The CPU plugin needs neither.
--
-- Windows: install() makes one header compile under C++23 (see below).
--
-- macOS is not listed: the host's downloader trusts /etc/ssl/cert.pem there,
-- which does not carry the root of storage.openvinotoolkit.org.
package = {
    spec = "2",
    name = "openvino",
    description = "OpenVINO official C/C++ inference runtime (Intel's toolkit archive)",
    homepage = "https://docs.openvino.ai",
    repo = "https://github.com/openvinotoolkit/openvino",
    licenses = {"Apache-2.0", "LicenseRef-Intel-OpenVINO-Distribution-License"},
    type = "package",
    archs = {"x86_64"},
    status = "stable",
    categories = {"lib", "ml"},
    keywords = {"openvino", "inference"},
    xpm = {
        linux = {
            deps = {
                runtime = { "xim:gcc-runtime@15.1.0", "xim:glibc@2.44.3" },
                build = { "xim:patchelf@0.19.3" },
            },
            exports = { runtime = { libdirs = { "runtime/lib/intel64" } } },
            ["latest"] = { ref = "2026.5.1" },
            ["2026.5.1"] = {
                x86_64 = {
                    url = "https://storage.openvinotoolkit.org/repositories/openvino/packages/2026.5.1/linux/openvino_toolkit_ubuntu22_2026.5.1.23908.ab249a03430_x86_64.tgz",
                    sha256 = "df010f3d9f592166884921520bc1474400cd921f0a267a3c9e00e4165c52b6cb",
                },
            },
        },
        windows = {
            exports = { runtime = { libdirs = { "runtime/bin/intel64/Release", "runtime/3rdparty/tbb/bin" } } },
            ["latest"] = { ref = "2026.5.1" },
            ["2026.5.1"] = {
                x86_64 = {
                    url = "https://storage.openvinotoolkit.org/repositories/openvino/packages/2026.5.1/windows/openvino_toolkit_windows_2026.5.1.23908.ab249a03430_x86_64.zip",
                    sha256 = "4a54ac06632cf29b26a9803c287e3a390975c1e6475a3eac94d5ab4e5f3bb6c7",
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

-- C++23 P2266 (simpler implicit move) turns `return arg;` in a lambda whose
-- return type is `decltype(arg)&` into an xvalue when `arg` is deduced as a
-- forwarding reference to a prvalue, and Clang then refuses to bind the
-- non-const lvalue reference. The branch is compiled only where
-- std::filesystem::path::string_type is wstring, i.e. on Windows.
local function patch_except_hpp(dir)
    local header = path.join(dir, "runtime", "include", "openvino", "core", "except.hpp")
    local content = os.isfile(header) and io.readfile(header)
    if not content then
        log.error("openvino: cannot read %s", header)
        return false
    end
    local old = "                return arg;\n"
    local new = "                return static_cast<decltype(arg)&>(arg);\n"
    if content:find(old, 1, true) then
        local replaced, count = content:gsub(old, new, 1)
        if count ~= 1 then
            log.error("openvino: expected one `return arg;` in %s, found %d", header, count)
            return false
        end
        io.writefile(header, replaced)
    elseif not content:find(new, 1, true) then
        log.error("openvino: %s does not have the expected `return arg;` line", header)
        return false
    end
    return true
end

local function farm_linux(dir)
    -- The automatic ELF pass would stamp DT_RUNPATH with the loader closure,
    -- and a library carrying DT_RUNPATH does not consult the executable's
    -- search path, so libopenvino could not find libtbb.
    if type(elfpatch.skip) == "function" then elfpatch.skip() end

    local lib = path.join(dir, "runtime", "lib", "intel64")
    local tbb = path.join(dir, "runtime", "3rdparty", "tbb", "lib")
    if os.isdir(tbb) then
        system.exec("cp -a " .. shell.quote(tbb) .. "/lib*.so* " .. shell.quote(lib) .. "/")
    end
    -- The one frontend upstream ships without a name to link against.
    shell.exec({ "ln", "-sfn", "libopenvino_ir_frontend.so.2651", path.join(lib, "libopenvino_ir_frontend.so") })

    local dep = pkginfo.build_dep("patchelf")
    local patchelf = dep and path.join(dep.path, "bin", "patchelf")
    if not patchelf or not os.isfile(patchelf) then
        log.error("openvino: the declared patchelf@0.19.3 is unavailable")
        return false
    end
    -- DT_RPATH (--force-rpath), not DT_RUNPATH: DT_RUNPATH is not inherited
    -- and suppresses the executable's search path, so the libraries would not
    -- see the loading program's libstdc++ and libgcc_s.
    system.exec("for f in " .. shell.quote(lib) .. "/*.so*; do [ -f \"$f\" ] && [ ! -L \"$f\" ] && "
        .. shell.quote(patchelf) .. " --force-rpath --set-rpath '$ORIGIN' \"$f\"; done")
    return true
end

function install()
    local build = "2026.5.1.23908.ab249a03430_x86_64"
    local ok = payload.unpack{
        extracted = { "openvino_toolkit_ubuntu22_" .. build, "openvino_toolkit_windows_" .. build },
        strip = 1,
    }
    if not ok then return false end
    local dir = pkginfo.install_dir()
    if not os.isfile(path.join(dir, "runtime", "include", "openvino", "openvino.hpp")) then
        log.error("openvino: the payload has no runtime/include/openvino/openvino.hpp")
        return false
    end
    if os.host() == "windows" then return patch_except_hpp(dir) end
    return farm_linux(dir)
end

function config()
    xvm.add(package.name, { type = "group" })
    return true
end

function uninstall()
    xvm.remove(package.name)
    return true
end
