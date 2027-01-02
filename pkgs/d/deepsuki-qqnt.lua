-- DeepSuki QQNT (openkal .okb bundle).
-- One upstream archive serves linux, macosx and windows on x86_64 and aarch64:
-- qqnt_onebot-openkal.tar.gz contains openkal/deepsuki-qqnt-<version>.okb
-- (multi-arch okb v1 manifest with x86_64 and aarch64 images).
-- Registered via xvm `format = "ok"` so the client's own libokrun loads the
-- bundle without an external xim:okrun dependency (see docs/14-openkal-programs.md
-- and pkgs/m/mcpp.lua).
-- Upstream GLOBAL release only; no CN mirror is verified yet.

local SHA256_0_4_1 = "f4f5b5ab0b452d1d2af96c7feb935236bdccc8031343be56c80362693cb87cb7"
local SHA256_0_4_2 = "84f477d635511b7ea34fd57a436f7efd97e176f28e1ada7dfee2bef464f97ad5"
local SHA256_0_4_3 = "a833016c7003da30d569fd53d5de584585ff4066a37cf1a2c2bb84c8ad1317b5"

local versions = {
    ["latest"] = { ref = "0.4.3" },
    ["0.4.3"] = {
        -- The bundle's libokrt imports oki_at_end, which the client's loader
        -- has from 2026.12.26.1: an older client takes 0.4.1.
        min_client = "2026.12.26.1",
        url = {
            GLOBAL = "https://github.com/xiaojiang233/DeepSukiQQNT/releases/download/v0.4.3/qqnt_onebot-openkal.tar.gz",
        },
        sha256 = {
            x86_64 = SHA256_0_4_3,
            aarch64 = SHA256_0_4_3,
        },
    },
    ["0.4.2"] = {
        -- The bundle's libokrt imports oki_at_end, which the client's loader
        -- has from 2026.12.26.1: an older client takes 0.4.1.
        min_client = "2026.12.26.1",
        url = {
            GLOBAL = "https://github.com/xiaojiang233/DeepSukiQQNT/releases/download/v0.4.2/qqnt_onebot-openkal.tar.gz",
        },
        sha256 = {
            x86_64 = SHA256_0_4_2,
            aarch64 = SHA256_0_4_2,
        },
    },
    ["0.4.1"] = {
        url = {
            GLOBAL = "https://github.com/xiaojiang233/DeepSukiQQNT/releases/download/v0.4.1/qqnt_onebot-openkal.tar.gz",
        },
        sha256 = {
            x86_64 = SHA256_0_4_1,
            aarch64 = SHA256_0_4_1,
        },
    },
}

package = {
    spec = "2",
    name = "deepsuki-qqnt",
    description = "DeepSuki QQNT: NTQQ protocol adapter and OneBot 11 server (dual-arch openkal .okb bundle)",
    type = "package",

    authors = {"xiaojiang233"},
    maintainers = {"https://github.com/xiaojiang233/DeepSukiQQNT/graphs/contributors"},
    licenses = {"AGPL-3.0-only"},
    repo = "https://github.com/xiaojiang233/DeepSukiQQNT",
    docs = "https://github.com/xiaojiang233/DeepSukiQQNT#readme",
    homepage = "https://github.com/xiaojiang233/DeepSukiQQNT",

    archs = {"x86_64", "aarch64"},
    status = "dev",
    categories = {"tools", "network", "openkal"},
    keywords = {"deepsuki", "qqnt", "onebot", "openkal", "okb", "c++26"},
    programs = {"deepsuki-qqnt"},
    xvm_enable = true,

    xpm = {
        openkal = versions,
        linux = versions,
        macosx = versions,
        windows = versions,
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")

local OKB = "deepsuki-qqnt.okb"

local function find_okb()
    local file = pkginfo.install_file()
    local base = file:replace(".tar.gz", "")
    local okb_name = "deepsuki-qqnt-" .. pkginfo.version() .. ".okb"
    local dir = path.directory(file)
    local candidates = {
        path.join(base, "openkal", okb_name),
        path.join(base, okb_name),
        path.join(dir, "openkal", okb_name),
        path.join(dir, okb_name),
    }
    for _, p in ipairs(candidates) do
        if os.isfile(p) then return p end
    end
    return nil
end

function install()
    local src = find_okb()
    if not src then
        raise("deepsuki-qqnt: archive does not contain deepsuki-qqnt-" .. pkginfo.version() .. ".okb")
    end
    os.tryrm(pkginfo.install_dir())
    os.mkdir(pkginfo.install_dir())
    os.cp(src, path.join(pkginfo.install_dir(), OKB), { force = true })
    if not os.isfile(path.join(pkginfo.install_dir(), OKB)) then
        raise("deepsuki-qqnt: failed to place " .. OKB .. " in install directory")
    end
    return true
end

function config()
    xvm.add("deepsuki-qqnt", { file = OKB, format = "ok" })
    return true
end

function uninstall()
    xvm.remove("deepsuki-qqnt")
    return true
end
