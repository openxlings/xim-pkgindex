package = {
    spec = "2",
    homepage = "https://gitlab.freedesktop.org/slirp/libslirp",

    name = "libslirp",
    description = "libslirp: user-mode TCP/IP networking library (libslirp.so.0)",

    maintainers = {"https://github.com/conda-forge/libslirp-feedstock"},
    licenses = {"BSD-3-Clause"},
    repo = "https://gitlab.freedesktop.org/slirp/libslirp",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"library", "networking"},
    keywords = {"libslirp", "slirp", "qemu", "networking"},

    xvm_enable = true,

    -- conda-forge's build, as published:
    --     libslirp-4.9.4-h1ea36c8_1.conda   (linux-64)
    --     libslirp-4.9.4-h7e0361d_1.conda   (linux-aarch64)
    -- Only the runtime library and its licence are kept: no header and no
    -- pkg-config file.
    xpm = {
        linux = {
            -- DT_NEEDED outside the payload (readelf -d): libglib-2.0.so.0 and
            -- libc. The build asks for glib 2.88.3 or newer.
            deps = { "xim:glibc", "xim:glib@>=2.88.3" },
            exports = {
                runtime = { libdirs = { "lib" } },
            },
            ["latest"] = { ref = "4.9.4" },
            ["4.9.4"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://conda.anaconda.org/conda-forge/linux-64/libslirp-4.9.4-h1ea36c8_1.conda",
                        CN = "https://gitcode.com/xlings-res-3/libslirp/releases/download/4.9.4/libslirp-4.9.4-h1ea36c8_1.conda",
                    },
                    sha256 = "e7443f16db2f3cdfcef3cc788ceb6bb0e23178cee40e868d87effde7d4f3955e",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://conda.anaconda.org/conda-forge/linux-aarch64/libslirp-4.9.4-h7e0361d_1.conda",
                        CN = "https://gitcode.com/xlings-res-3/libslirp/releases/download/4.9.4/libslirp-4.9.4-h7e0361d_1.conda",
                    },
                    sha256 = "0d2f02f1cfd1a2367d0669561906d5f197a654c65b03dfa954c3b9a74d74cc48",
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

-- A .conda file is a zip of `pkg-*.tar.zst` (the files) and `info-*.tar.zst`
-- (metadata, with the licences). Both are unpacked under `scratch`.
local function unpack_conda(scratch)
    local outer = path.join(scratch, "conda")
    local parts = { pkg = path.join(scratch, "pkg"), info = path.join(scratch, "info") }
    fs.mkdir(outer)
    fs.extract(tostring(pkginfo.install_file()), outer)
    for part, into in pairs(parts) do
        local tar
        for _, file in ipairs(fs.files(outer) or {}) do
            local name = path.filename(file)
            if name:sub(1, #part + 1) == part .. "-" and name:match("%.tar%.zst$") then
                tar = file
            end
        end
        if not tar then
            raise("libslirp: no " .. part .. "-*.tar.zst in " .. tostring(pkginfo.install_file()))
        end
        fs.mkdir(into)
        fs.extract(tar, into)
    end
    return parts
end

function install()
    local dir = pkginfo.install_dir()
    local scratch = path.join(dir, ".unpack")
    fs.remove(dir)
    fs.mkdir(path.join(dir, "lib"))
    fs.mkdir(path.join(dir, "licenses"))

    local parts = unpack_conda(scratch)
    for _, name in ipairs({ "libslirp.so", "libslirp.so.0", "libslirp.so.0.4.0" }) do
        fs.move(path.join(parts.pkg, "lib", name), path.join(dir, "lib", name))
    end
    fs.move(path.join(parts.info, "info", "licenses", "COPYRIGHT"),
            path.join(dir, "licenses", "COPYRIGHT"))
    fs.remove(scratch)

    -- Write the run path against the declared dependencies (the upstream one
    -- is $ORIGIN alone).
    selfcontain.seal(dir)
    return fs.is_file(path.join(dir, "lib", "libslirp.so.0"))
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
