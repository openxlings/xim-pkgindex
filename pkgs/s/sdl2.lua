package = {
    spec = "2",
    homepage = "https://libsdl.org/",

    name = "sdl2",
    description = "SDL 2: window, input, audio and rendering library (libSDL2-2.0.so.0)",

    maintainers = {"https://github.com/conda-forge/sdl2-feedstock"},
    licenses = {"Zlib"},
    repo = "https://github.com/libsdl-org/SDL",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"library", "graphics"},
    keywords = {"sdl", "sdl2", "libsdl2", "window", "graphics"},

    xvm_enable = true,

    -- conda-forge's build, as published:
    --     sdl2-2.30.10-h63c27ac_1.conda   (linux-64)
    --     sdl2-2.30.10-h93e764a_1.conda   (linux-aarch64)
    -- This is SDL 2 itself. conda-forge's later `sdl2` packages are
    -- sdl2-compat, which needs SDL 3.
    --
    -- Only the runtime library and its licence are kept: no header and no
    -- pkg-config file.
    xpm = {
        linux = {
            -- DT_NEEDED (readelf -d): glibc's libraries alone. The rest SDL
            -- opens with dlopen(): libX11, libXext and libXfixes, declared
            -- here, serve a window on X11. The libraries it would open for
            -- OpenGL, Vulkan and audio (libGL, libEGL, libvulkan, libasound,
            -- libpulse) are not declared.
            deps = {
                "xim:glibc",
                "xim:libX11@>=1.8",
                "xim:libXext@>=1.3",
                "xim:libXfixes@>=6.0",
            },
            exports = {
                runtime = { libdirs = { "lib" } },
            },
            ["latest"] = { ref = "2.30.10" },
            ["2.30.10"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://conda.anaconda.org/conda-forge/linux-64/sdl2-2.30.10-h63c27ac_1.conda",
                        CN = "https://gitcode.com/xlings-res-2/sdl2/releases/download/2.30.10/sdl2-2.30.10-h63c27ac_1.conda",
                    },
                    sha256 = "685a55d71f4dee5f9ff23dfc063b0499335f073319d1111a36c3a2a056c74d4d",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://conda.anaconda.org/conda-forge/linux-aarch64/sdl2-2.30.10-h93e764a_1.conda",
                        CN = "https://gitcode.com/xlings-res-2/sdl2/releases/download/2.30.10/sdl2-2.30.10-h93e764a_1.conda",
                    },
                    sha256 = "e0c8220d19f611d2c981c122437a809d76e7e9ec8c2ea76484c9cace28cb1e15",
                },
                revision = 1,
                floor = 0,
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.selfcontain")
import("xim.pkgindex.sysroot")

-- A .conda file is a zip of `pkg-*.tar.zst` (the files, and this build's
-- licence under info/) and `info-*.tar.zst` (metadata). The first is unpacked,
-- under `scratch`.
local function unpack_conda(scratch)
    local outer = path.join(scratch, "conda")
    local into = path.join(scratch, "pkg")
    fs.mkdir(outer)
    fs.extract(tostring(pkginfo.install_file()), outer)
    for _, file in ipairs(fs.files(outer) or {}) do
        if path.filename(file):match("^pkg%-.*%.tar%.zst$") then
            fs.mkdir(into)
            fs.extract(file, into)
            return into
        end
    end
    raise("sdl2: no pkg-*.tar.zst in " .. tostring(pkginfo.install_file()))
end

function install()
    local dir = pkginfo.install_dir()
    local scratch = path.join(dir, ".unpack")
    fs.remove(dir)
    fs.mkdir(path.join(dir, "lib"))
    fs.mkdir(path.join(dir, "licenses"))

    local payload = unpack_conda(scratch)
    for _, name in ipairs({ "libSDL2.so", "libSDL2-2.0.so.0", "libSDL2-2.0.so.0.3000.10" }) do
        fs.move(path.join(payload, "lib", name), path.join(dir, "lib", name))
    end
    fs.move(path.join(payload, "info", "licenses", "LICENSE.txt"),
            path.join(dir, "licenses", "LICENSE.txt"))
    fs.remove(scratch)

    -- Write the run path against the declared dependencies (the upstream one
    -- is $ORIGIN alone).
    selfcontain.seal(dir)
    return fs.is_file(path.join(dir, "lib", "libSDL2-2.0.so.0"))
end

function config()
    local dir = pkginfo.install_dir()
    local binding = package.name .. "@" .. pkginfo.version()
    xvm.add(package.name, { type = "group" })
    sysroot.declare_libs(dir, "lib", binding, pkginfo.version())
    return true
end

function uninstall()
    xvm.remove(package.name)
    return true
end
