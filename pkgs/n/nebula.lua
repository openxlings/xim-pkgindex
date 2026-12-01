-- Nebula is a portable overlay-network daemon and offline certificate utility.
-- The release bundles both commands in flat Linux tarballs and macOS/Windows
-- zips; Windows also ships the Wintun runtime and its license in the archive.
-- Release v1.12.0 assets below were downloaded and verified against the
-- upstream SHASUM256.txt. The macOS binaries are universal x86_64/arm64
-- Mach-O files. Updates are manually maintained until a mixed asset naming
-- matrix (including the single universal Darwin zip) has a verified updater
-- plan; each release needs asset-hash and universal-architecture checks.
package = {
    spec = "2",

    name = "nebula",
    description = "Scalable overlay networking tool and certificate utility",
    homepage = "https://nebula.defined.net/",
    repo = "https://github.com/slackhq/nebula",
    docs = "https://nebula.defined.net/docs/",
    licenses = {"MIT"},

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "tools"},
    keywords = {"nebula", "overlay", "network", "vpn", "certificates"},
    programs = {"nebula", "nebula-cert"},
    xvm_enable = true,

    xpm = {
        linux = {
            ["latest"] = { ref = "1.12.0" },
            ["1.12.0"] = {
                x86_64 = {
                    url = "https://github.com/slackhq/nebula/releases/download/v1.12.0/nebula-linux-amd64.tar.gz",
                    sha256 = "44bf6ae565cf7e5391ca49e8c5f9e3b825755c385eacf79a1f0d28a0b7d3fe51",
                },
                aarch64 = {
                    url = "https://github.com/slackhq/nebula/releases/download/v1.12.0/nebula-linux-arm64.tar.gz",
                    sha256 = "1279bdde8ccaa0e8c0f90276a295cb471a1d10b5a5308d68d3ed519803df503a",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "1.12.0" },
            ["1.12.0"] = {
                x86_64 = {
                    url = "https://github.com/slackhq/nebula/releases/download/v1.12.0/nebula-darwin.zip",
                    sha256 = "fa9c408ec42bfd7391055ab81fb8571d4f27a046aa82481e8dab6230205a049a",
                },
                aarch64 = {
                    url = "https://github.com/slackhq/nebula/releases/download/v1.12.0/nebula-darwin.zip",
                    sha256 = "fa9c408ec42bfd7391055ab81fb8571d4f27a046aa82481e8dab6230205a049a",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "1.12.0" },
            ["1.12.0"] = {
                x86_64 = {
                    url = "https://github.com/slackhq/nebula/releases/download/v1.12.0/nebula-windows-amd64.zip",
                    sha256 = "a0eabdf9932a09db63b6f40206ffae101242b0070291bdadb54a00783b0e8826",
                },
                aarch64 = {
                    url = "https://github.com/slackhq/nebula/releases/download/v1.12.0/nebula-windows-arm64.zip",
                    sha256 = "be86af8e011df7eef889534f24a7249b30d1da6a15a257cce3806a763c695e68",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function is_windows()
    return os.getenv("SystemRoot") ~= nil or os.getenv("SYSTEMROOT") ~= nil
end

local function required_files()
    local files = is_windows() and {"nebula.exe", "nebula-cert.exe"} or {"nebula", "nebula-cert"}
    if is_windows() then
        table.insert(files, "dist/windows/wintun/include/wintun.h")
        table.insert(files, "dist/windows/wintun/bin/x86/wintun.dll")
        table.insert(files, "dist/windows/wintun/bin/arm/wintun.dll")
        table.insert(files, "dist/windows/wintun/bin/arm64/wintun.dll")
        table.insert(files, "dist/windows/wintun/bin/amd64/wintun.dll")
        table.insert(files, "dist/windows/wintun/README.md")
        table.insert(files, "dist/windows/wintun/LICENSE.txt")
    end
    return files
end

local function join(dir, name)
    return dir .. "/" .. name
end

local function quote(value)
    return '"' .. tostring(value):gsub('"', '\\"') .. '"'
end

function installed()
    local dir = pkginfo.install_dir()
    for _, name in ipairs(required_files()) do
        if not os.isfile(join(dir, name)) then return false end
    end
    return true
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)

    if is_windows() then
        -- payload.unpack pins zip extraction to the Windows system bsdtar and
        -- keeps the adjacent Wintun runtime files and license intact.
        payload.unpack{}
    elseif archive:match("%.zip$") then
        -- The macOS release is a flat universal-binary zip.
        os.exec("unzip -o " .. quote(archive) .. " -d " .. quote(dir))
    else
        -- Linux tarballs contain two files at their root. xlings may already
        -- have unpacked them beside the archive; otherwise unpack the verified
        -- archive here before moving both commands into the install directory.
        local archive_name = archive:gsub("\\\\", "/"):match("([^/]+)$") or archive
        local extracted = archive_name:gsub("%.tar%.gz$", "")
        local root = ""
        if os.isfile("nebula") and os.isfile("nebula-cert") then
            root = ""
        elseif os.isfile(extracted .. "/nebula") and os.isfile(extracted .. "/nebula-cert") then
            root = extracted .. "/"
        else
            os.exec("tar -xzf " .. quote(archive))
        end
        os.mv(root .. "nebula", join(dir, "nebula"))
        os.mv(root .. "nebula-cert", join(dir, "nebula-cert"))
    end

    payload.require(required_files())
    return true
end

function config()
    local bindir = pkginfo.install_dir()
    xvm.add("nebula", { bindir = bindir })
    xvm.add("nebula-cert", { bindir = bindir })
    return true
end

function uninstall()
    xvm.remove("nebula-cert")
    xvm.remove("nebula")
    return true
end
