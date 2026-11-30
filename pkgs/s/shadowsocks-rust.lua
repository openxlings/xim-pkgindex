-- Official v1.25.0 archives, verified against upstream SHA256 sidecars.
-- Linux uses static musl builds. Windows upstream provides x86_64 only;
-- the GNU build imports Windows system DLLs, not the MSVC redistributable.
-- Install commands only: never start services or modify proxy/network settings.
package = {
    spec = "2",
    name = "shadowsocks-rust",
    description = "Rust implementation of the Shadowsocks encrypted proxy protocol",
    homepage = "https://shadowsocks.org",
    authors = {"Shadowsocks contributors"},
    maintainers = {"shadowsocks-rust"},
    licenses = {"MIT"},
    repo = "https://github.com/shadowsocks/shadowsocks-rust",
    docs = "https://github.com/shadowsocks/shadowsocks-rust#readme",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "tools"},
    keywords = {"shadowsocks", "proxy", "sslocal", "ssserver", "ssurl"},
    programs = {"sslocal", "ssserver", "ssurl", "ssmanager", "ssservice"},
    xvm_enable = true,

    -- Manual updates retain an explicit review of the platform-specific command
    -- inventory (including Windows-only sswinservice) and runtime requirements.
    -- No unverified CN or xlings-res mirror is declared.
    xpm = {
        linux = {
            source = "https://github.com/shadowsocks/shadowsocks-rust/releases/download/v${version}/shadowsocks-v${version}.${arch}-unknown-linux-musl.tar.xz",
            ["latest"] = { ref = "1.25.0" },
            ["1.25.0"] = {
                sha256 = {
                    x86_64 = "8439bf43c324b0fc273e663d0b1f8926fd8f666cbd1e0fd59b35096f0e778e92",
                    aarch64 = "2c24915b56a05effdab5898848bacfbcb625bc277b18febafc7a3aa45f87f3b0",
                },
            },
        },
        macosx = {
            source = "https://github.com/shadowsocks/shadowsocks-rust/releases/download/v${version}/shadowsocks-v${version}.${arch}-apple-darwin.tar.xz",
            ["latest"] = { ref = "1.25.0" },
            ["1.25.0"] = {
                sha256 = {
                    x86_64 = "f4d7e8d9e3fe905c5c4a28e05593f2bcbd247e1618454c7996b81d951556282a",
                    aarch64 = "58e0caf0cc9266c4ea226f38aa20fb28c1be12efc87a73cf5903197867555208",
                },
            },
        },
        windows = {
            source = "https://github.com/shadowsocks/shadowsocks-rust/releases/download/v${version}/shadowsocks-v${version}.${arch}-pc-windows-gnu.zip",
            ["latest"] = { ref = "1.25.0" },
            ["1.25.0"] = {
                sha256 = {
                    x86_64 = "5995a0f976f87bcbc2163a610cf837020c442ca9d9bed842cb7cf49a98aec6e2",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

local PROGRAMS = { "sslocal", "ssserver", "ssurl", "ssmanager", "ssservice" }
local POSIX_FILES = { "sslocal", "ssserver", "ssurl", "ssmanager", "ssservice" }
local WINDOWS_FILES = { "sslocal.exe", "ssserver.exe", "ssurl.exe", "ssmanager.exe", "ssservice.exe", "sswinservice.exe" }

function installed()
    return payload.present(POSIX_FILES) or payload.present(WINDOWS_FILES)
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local parent = archive:match("^(.*)/[^/]+$") or "."
    local windows = archive:match("%.zip$") ~= nil
    local files = windows and WINDOWS_FILES or POSIX_FILES
    local dir = pkginfo.install_dir()

    -- The official archives are flat. Tar payloads are extracted beside the
    -- archive; an unextracted Windows zip uses payload's absolute system tar.
    if os.isfile(parent .. "/" .. files[1]) then
        os.tryrm(dir)
        fs.mkdir_p(dir)
        for _, file in ipairs(files) do
            os.mv(parent .. "/" .. file, dir .. "/" .. file)
        end
    elseif windows then
        payload.unpack{}
    else
        error("shadowsocks-rust: extracted binaries not found in " .. parent)
    end
    if not windows then
        for _, file in ipairs(files) do
            shell.exec({ "chmod", "+x", dir .. "/" .. file })
        end
    end
    return payload.require(files)
end

function config()
    local dir = pkginfo.install_dir()
    local windows = os.isfile(dir .. "/sswinservice.exe")
    payload.require(windows and WINDOWS_FILES or POSIX_FILES)
    for _, program in ipairs(PROGRAMS) do
        xvm.add(program, { bindir = dir })
    end
    if windows then
        xvm.add("sswinservice", { bindir = dir })
    end
    xvm.add("shadowsocks-rust", { type = "group" })
    return true
end

function uninstall()
    for _, program in ipairs(PROGRAMS) do
        xvm.remove(program)
    end
    if os.isfile(pkginfo.install_dir() .. "/sswinservice.exe") then
        xvm.remove("sswinservice")
    end
    xvm.remove("shadowsocks-rust")
    return true
end
