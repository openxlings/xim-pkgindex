-- Noema (openkal .okb bundle).
-- One upstream archive serves linux, macosx and windows on x86_64 and aarch64:
-- noema-openkal.tar.gz contains openkal/noema-<version>.okb
-- (multi-arch okb v1 manifest with x86_64 and aarch64 images), plus the
-- prebuilt web/dist panel and config/noema.example.json.
-- Registered via xvm `format = "ok"` so the client's own libokrun loads the
-- bundle without an external xim:okrun dependency (see docs/14-openkal-programs.md
-- and pkgs/d/deepsuki-qqnt.lua).
-- Upstream GLOBAL release only; no CN mirror is verified yet.

local SHA256_0_0_1_RC1 = "44a2bd27ffcbd7e3530d6e306b5516dc62fc8df59219f4a1150bb63dace87680"
local SHA256_0_0_1_RC2 = "391397a082eaef34bd66fe50d1bb81f2b2a3b73f34df40261ef7b12c2ef1ee02"
local SHA256_0_0_1_RC4 = "3c5b5e4dafb0d0889fb68fb34e787fb6fba35ea64077abbe00ede2cfb3df0157"
local SHA256_0_0_1 = "c36633f1f8bc1e409fd3a6801b803779b9ebc44c9a5b11532043977f0040bdd3"

local versions = {
    ["latest"] = { ref = "0.0.1" },
    ["0.0.1"] = {
        url = {
            GLOBAL = "https://github.com/ACG-j/noema/releases/download/v0.0.1/noema-openkal.tar.gz",
        },
        sha256 = {
            x86_64 = SHA256_0_0_1,
            aarch64 = SHA256_0_0_1,
        },
    },
    ["0.0.1-rc4"] = {
        url = {
            GLOBAL = "https://github.com/ACG-j/noema/releases/download/v0.0.1-rc4/noema-openkal.tar.gz",
        },
        sha256 = {
            x86_64 = SHA256_0_0_1_RC4,
            aarch64 = SHA256_0_0_1_RC4,
        },
    },
    ["0.0.1-rc2"] = {
        url = {
            GLOBAL = "https://github.com/ACG-j/noema/releases/download/v0.0.1-rc2/noema-openkal.tar.gz",
        },
        sha256 = {
            x86_64 = SHA256_0_0_1_RC2,
            aarch64 = SHA256_0_0_1_RC2,
        },
    },
    ["0.0.1-rc1"] = {
        url = {
            GLOBAL = "https://github.com/ACG-j/noema/releases/download/v0.0.1-rc1/noema-openkal.tar.gz",
        },
        sha256 = {
            x86_64 = SHA256_0_0_1_RC1,
            aarch64 = SHA256_0_0_1_RC1,
        },
    },
}

package = {
    spec = "2",
    name = "noema",
    namespace = "acg-j",
    description = "Noema: lightweight multi-Agent <-> multi-IM channel bridge managed with xlings subos (dual-arch openkal .okb bundle)",
    type = "package",

    authors = {"ACG-j"},
    maintainers = {"https://github.com/ACG-j/noema/graphs/contributors"},
    licenses = {"MIT"},
    repo = "https://github.com/ACG-j/noema",
    docs = "https://github.com/ACG-j/noema#readme",
    homepage = "https://github.com/ACG-j/noema",

    archs = {"x86_64", "aarch64"},
    status = "dev",
    categories = {"tools", "network", "openkal"},
    keywords = {"noema", "agent", "acp", "onebot", "subos", "openkal", "okb", "c++26"},
    programs = {"noema"},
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

local OKB = "noema.okb"

local function find_root()
    local file = pkginfo.install_file()
    local base = file:replace(".tar.gz", "")
    local dir = path.directory(file)
    local okb_name = "noema-" .. pkginfo.version() .. ".okb"
    local candidates = {
        path.join(base, "noema-openkal"),
        base,
        path.join(dir, "noema-openkal"),
        dir,
    }
    for _, root in ipairs(candidates) do
        if os.isfile(path.join(root, "openkal", okb_name)) or os.isfile(path.join(root, okb_name)) then
            return root, okb_name
        end
    end
    return nil, okb_name
end

function install()
    local root, okb_name = find_root()
    if not root then
        raise("noema: archive does not contain " .. okb_name)
    end
    local src = path.join(root, "openkal", okb_name)
    if not os.isfile(src) then
        src = path.join(root, okb_name)
    end
    local dst_dir = pkginfo.install_dir()
    os.tryrm(dst_dir)
    os.mkdir(dst_dir)
    os.cp(src, path.join(dst_dir, OKB), { force = true })
    if os.isdir(path.join(root, "web")) then
        os.cp(path.join(root, "web"), path.join(dst_dir, "web"), { force = true })
    end
    if os.isdir(path.join(root, "config")) then
        os.cp(path.join(root, "config"), path.join(dst_dir, "config"), { force = true })
    end
    if os.isfile(path.join(root, "LICENSE")) then
        os.cp(path.join(root, "LICENSE"), path.join(dst_dir, "LICENSE"), { force = true })
    end
    if not os.isfile(path.join(dst_dir, OKB)) then
        raise("noema: failed to place " .. OKB .. " in install directory")
    end
    return true
end

function config()
    xvm.add("noema", { file = OKB, format = "ok" })
    return true
end

function uninstall()
    xvm.remove("noema")
    return true
end
