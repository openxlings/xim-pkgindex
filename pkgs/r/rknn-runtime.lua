-- rknn-runtime -- Rockchip's NPU runtime (librknnrt) and its C headers, for Linux aarch64.
--
-- Every file is Rockchip's own, from airockchip/rknn-toolkit2 at the commit of the release's tag. The
-- repository attaches nothing to its releases and its tree is gigabytes, so the entry downloads the
-- runtime library and install() asks xlings for the other files of the same commit, each by its sha256
-- (an xlings without fs.download: the index's curl, a declared build dependency). Nothing is rehosted,
-- so there is no CN mirror: neither licence (the RKNN SDK License at 2.5.0,
-- Rockchip's copyright statement at 2.3.2) expressly permits redistributing the unmodified files.
--
-- mcpp-index's compat.rknn binds this payload. A new version is added by hand: its commit, its
-- runtime's sha256 and the sha256 of each file below.
package = {
    spec = "2",
    name = "rknn-runtime",
    namespace = "airockchip",
    description = "Rockchip RKNN NPU runtime (librknnrt) and C headers, prebuilt by Rockchip",
    homepage = "https://github.com/airockchip/rknn-toolkit2",
    repo = "https://github.com/airockchip/rknn-toolkit2",
    licenses = {"LicenseRef-Rockchip-RKNN-License"},
    type = "package",
    archs = {"aarch64"},
    status = "stable",
    categories = {"lib"},
    keywords = {"rknn", "rknpu", "npu", "rockchip"},

    xpm = {
        linux = {
            deps = {
                runtime = { "xim:gcc-runtime@15.1.0", "xim:glibc" },
                build = { "xim:curl@8.22.0" },
            },
            exports = { runtime = { libdirs = { "lib" } } },
            ["latest"] = { ref = "2.5.0" },
            ["2.5.0"] = {
                aarch64 = {
                    url = "https://raw.githubusercontent.com/airockchip/rknn-toolkit2/2c723177a94fac65cbc036d722907ddbc91980cf/rknpu2/runtime/Linux/librknn_api/aarch64/librknnrt.so",
                    sha256 = "4b6cc575bedf8952b13db4b1190fa3b3d2ac213f00be774ff6ccd19d651970c0",
                },
            },
            ["2.3.2"] = {
                aarch64 = {
                    url = "https://raw.githubusercontent.com/airockchip/rknn-toolkit2/42aa1d426c0a9e0869b6374edba009f7208a1926/rknpu2/runtime/Linux/librknn_api/aarch64/librknnrt.so",
                    sha256 = "d31fc19c85b85f6091b2bd0f6af9d962d5264a4e410bfb536402ec92bac738e8",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.fs")
import("xim.libxpkg.log")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.shell")

local RAW = "https://raw.githubusercontent.com/airockchip/rknn-toolkit2/"
local API = "rknpu2/runtime/Linux/librknn_api/"
local FLOAT16 = "rknpu2/examples/3rdparty/fp16/Float16.h"

-- The files of a version beside librknnrt.so: { directory in the payload, upstream path, sha256 }.
local RELEASES = {
    ["2.5.0"] = {
        commit = "2c723177a94fac65cbc036d722907ddbc91980cf",
        files = {
            { "lib", API .. "aarch64/librknnmrt.so", "6283d5b93e05897f5f9a6ec3dcc990a86fafab6fa230f1d51c717fdb77ac00c6" },
            { "include", API .. "include/rknn_api.h", "2d4160cd868efd7b83a72587e411c16d6972da5876e067bd73665cea778ce666" },
            { "include", API .. "include/rknn_custom_op.h", "af5983da0ca244ca31dc3162aa683322b0285531196c7a770f29cd2e3b8ccaa6" },
            { "include", API .. "include/rknn_matmul_api.h", "aaadd9a7118de30a06b222996b6731db77095d00f5931a7a98c83a67f14a4d42" },
            { "include", FLOAT16, "b394d3177c419c0be391478551e60b002b758804e6548ae697915f565bfa5dd5" },
            { ".", "LICENSE", "d005b4a9a787ac1023fc7d353d9f263047e892b4edb9207303915e4a29b93c8e" },
        },
    },
    ["2.3.2"] = {
        commit = "42aa1d426c0a9e0869b6374edba009f7208a1926",
        files = {
            { "include", API .. "include/rknn_api.h", "c48e11a6f41b451a5fd1e4ad774ea60252d3d94f78bee9b21ea3d21b21deba9a" },
            { "include", API .. "include/rknn_custom_op.h", "af5983da0ca244ca31dc3162aa683322b0285531196c7a770f29cd2e3b8ccaa6" },
            { "include", API .. "include/rknn_matmul_api.h", "aaadd9a7118de30a06b222996b6731db77095d00f5931a7a98c83a67f14a4d42" },
            { "include", FLOAT16, "b394d3177c419c0be391478551e60b002b758804e6548ae697915f565bfa5dd5" },
            { ".", "LICENSE", "d846f57d942c7dfdca7b8b54f9e8bb39e1e226790dc4f5ee205d6fd678961720" },
        },
    },
}

-- The index's curl looks for Debian's CA bundle. A system that keeps it elsewhere has to name it, as
-- curl.lua does for the command it registers.
local function ca_option()
    if os.isfile("/etc/ssl/certs/ca-certificates.crt") then return "" end
    for _, file in ipairs({ "/etc/pki/tls/certs/ca-bundle.crt", "/etc/ssl/ca-bundle.pem", "/etc/ssl/cert.pem" }) do
        if os.isfile(file) then return "--cacert " .. shell.quote(file) .. " " end
    end
    return ""
end

local function fetch_with_curl(release, dir)
    local dep = pkginfo.build_dep("curl")
    local curl = dep and path.join(dep.path, "bin", "curl")
    if not curl or not os.isfile(curl) then
        log.error("rknn-runtime: the declared curl@8.22.0 is unavailable")
        return false
    end
    local download = shell.quote(curl) .. " -fsSL --retry 3 " .. ca_option() .. "-o "
    for _, file in ipairs(release.files) do
        local into, source, sha256 = file[1], file[2], file[3]
        local to = path.join(dir, into, path.filename(source))
        system.exec(download .. shell.quote(to) .. " " .. shell.quote(RAW .. release.commit .. "/" .. source))
        system.exec("echo " .. shell.quote(sha256 .. "  " .. to) .. " | sha256sum -c -")
    end
    return true
end

function install()
    local release = RELEASES[pkginfo.version()]
    if not release then
        log.error("rknn-runtime: no file list for %s", pkginfo.version())
        return false
    end
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    os.mkdir(dir)
    os.mkdir(path.join(dir, "lib"))
    os.mkdir(path.join(dir, "include"))
    os.mv(pkginfo.install_file(), path.join(dir, "lib", "librknnrt.so"))
    -- Asked of xlings by their digests. An xlings before 2026.12.31.1 has no fs.download.
    if not fs.download then return fetch_with_curl(release, dir) end
    local wanted = {}
    for i, file in ipairs(release.files) do
        wanted[i] = { url = RAW .. release.commit .. "/" .. file[2], sha256 = file[3] }
    end
    for i, got in ipairs(fs.download(wanted)) do
        fs.copy(got, path.join(dir, release.files[i][1], path.filename(release.files[i][2])))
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
