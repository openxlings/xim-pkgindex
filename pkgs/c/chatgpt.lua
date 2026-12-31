local base = "https://persistent.oaistatic.com/codex-app-prod/"

local function deb(version, arch, sha256)
    return {
        url = base .. "linux/deb/pool/main/c/chatgpt/chatgpt_" .. version .. "_" .. arch .. ".deb",
        sha256 = sha256,
    }
end

local function mac(version, sha256)
    return { aarch64 = {
        url = base .. "ChatGPT-darwin-arm64-" .. version .. ".zip",
        sha256 = sha256,
    } }
end

package = {
    spec = "2",
    -- 官方按平台独立发布，Linux 与 macOS 的可访问版本和最新版本号不同
    platform_versions_diverge = true,
    name = "chatgpt",
    description = "Official ChatGPT desktop app with xlings-managed versions",
    homepage = "https://learn.chatgpt.com/docs/app",
    docs = "https://learn.chatgpt.com/docs/linux/linux-app",
    licenses = {"LicenseRef-OpenAI-Proprietary"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "dev",
    categories = {"app", "ai", "tools"},
    keywords = {"chatgpt", "openai", "desktop"},
    programs = {"chatgpt"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://persistent.oaistatic.com/codex-app-prod/appcast.xml",
            -- Upstream numbers Linux deb-pool and macOS appcast releases
            -- independently; latest and PR additions are per platform.
            divergence = "platform",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://persistent.oaistatic.com/codex-app-prod/linux/deb/pool/main/c/chatgpt/chatgpt_${version}_amd64.deb",
                    },
                    macosx = {
                        aarch64 = "https://persistent.oaistatic.com/codex-app-prod/ChatGPT-darwin-arm64-${version}.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            -- Linux arm64 debs exist upstream, but glibc and gcc-runtime have
            -- no arm64 payload yet, so only x86_64 is offered here.
            --
            -- Put first on every ELF's RUNPATH by elfpatch: the bundled
            -- libvips the native image module links against.
            exports = { runtime = { libdirs = {
                "app",
                "app/resources/cua_node/lib/node_modules/@img/sharp-libvips-linux-x64/lib",
            } } },
            -- Grouped by how the app reaches them. Everything under `runtime`
            -- is the app's own closure; 7zip only unpacks the deb in
            -- install(), so it is a build dep and is never put on the user's
            -- PATH. install() reaches it by pkginfo.build_dep("7zip") -- the
            -- bare name, because xlings exports the payload namespace-free
            -- (XLINGS_BUILDDEP_7ZIP_PATH) and libxpkg <= 0.0.59 spells the key
            -- from the string it is given, so "xim:7zip" misses on every
            -- released client.
            deps = {
                runtime = {
                    -- DT_NEEDED of ChatGPT and its native modules (readelf -d)
                    "xim:glibc", "xim:gcc-runtime", "xim:glib", "xim:dbus", "xim:expat",
                    "xim:nss", "xim:nspr", "xim:atk", "xim:at-spi2-atk", "xim:at-spi2-core",
                    "xim:libcups", "xim:cairo", "xim:pango", "xim:gdk-pixbuf", "xim:gtk3",
                    "xim:libxcb", "xim:libxkbcommon", "xim:libX11", "xim:libXext",
                    "xim:libXcomposite", "xim:libXdamage", "xim:libXfixes", "xim:libXrandr",
                    "xim:alsa-lib", "xim:mesa", "xim:libudev", "xim:libusb", "xim:openssl",
                    "xim:tpm2-tss",
                    -- dlopen'd by Chromium/Electron: the keyring-backed credential
                    -- store (without it: a plain-text store) and notifications
                    "xim:libsecret", "xim:libnotify",
                    -- GL/EGL/Vulkan discovery for the GPU process
                    "xim:graphics",
                },
                build = { "xim:7zip@26.02" },
            },
            ["latest"] = { ref = "26.1120.50957" },
            ["26.1103.31037"] = {
                x86_64 = {
                    url = "https://persistent.oaistatic.com/codex-app-prod/linux/deb/pool/main/c/chatgpt/chatgpt_26.1103.31037_amd64.deb",
                    sha256 = "32fed80ad3f8caf666e5860022361e9709d64aa318cfb19f548e8b458d4f6793",
                },
            },
            ["26.1029.61003"] = {
                x86_64 = {
                    url = "https://persistent.oaistatic.com/codex-app-prod/linux/deb/pool/main/c/chatgpt/chatgpt_26.1029.61003_amd64.deb",
                    sha256 = "f3af8afec5d25c228eb6f4dbd9cfde0fea7ca5e4b42aff0145a1ded273d01b2d",
                },
            },
            ["26.1103.32239"] = {
                x86_64 = {
                    url = "https://persistent.oaistatic.com/codex-app-prod/linux/deb/pool/main/c/chatgpt/chatgpt_26.1103.32239_amd64.deb",
                    sha256 = "18c108808ea2c52fb8dbf92d3362d27741e3382c5891bd4ae903a9b5781364ef",
                },
            },
            ["26.1023.51421"] = {
                x86_64 = {
                    url = "https://persistent.oaistatic.com/codex-app-prod/linux/deb/pool/main/c/chatgpt/chatgpt_26.1023.51421_amd64.deb",
                    sha256 = "4484dc2b54fc0978beb23b8d8d717494e4e0b4fbeab0a876739105e50b44de5a",
                },
            },
            ["26.1023.50603"] = {
                x86_64 = {
                    url = "https://persistent.oaistatic.com/codex-app-prod/linux/deb/pool/main/c/chatgpt/chatgpt_26.1023.50603_amd64.deb",
                    sha256 = "f5c9bf2f0a3d50c13917af61185a791f520e5839909fea822d886be35b121b26",
                },
            },
            ["26.1016.61520"] = {
                x86_64 = deb("26.1016.61520", "amd64", "9add622916c5fa3861afd95081af77e25488c108ca9c543e1f67560b390d28d4"),
            },
            ["26.1016.51333"] = {
                x86_64 = deb("26.1016.51333", "amd64", "c79f7fd24fd7d8b6439942a97306c5613d8e049903d893f136a05bfed551dc8a"),
            },
            ["26.1013.40934"] = {
                x86_64 = deb("26.1013.40934", "amd64", "3ca59e7f9a6641b9e2fb9ad680683784b5ab8026ff7418fb212a0ebe5df3a1d7"),
            },
            ["26.1013.31256"] = {
                x86_64 = deb("26.1013.31256", "amd64", "70ccf2b9bf78098e7bbbfddbf1ee196a8fdd42beb7e77f16dd42faba36403324"),
            },
            ["26.1007.71326"] = {
                x86_64 = deb("26.1007.71326", "amd64", "0e006b4931712f5a90d4cd04972c6e0b533cedcdfdb2b51946d5b9367471f556"),
            },
            ["26.1007.21434"] = {
                x86_64 = deb("26.1007.21434", "amd64", "276b5341c3d74b261d3ad52106f7fa7edde06841e4767fe2a40cb54099b1f3ed"),
            },
            ["26.1002.52244"] = {
                x86_64 = deb("26.1002.52244", "amd64", "9498e417131a278bce35bfff6275d252c0d332f17afc0313e0b782749f4d348a"),
            },
            ["26.1002.51308"] = {
                x86_64 = deb("26.1002.51308", "amd64", "ce59a61b94def49cc921d694ef9521ec174eb8b65fdb0c285e3ba8e45231a21f"),
            },
            ["26.930.61225"] = {
                x86_64 = deb("26.930.61225", "amd64", "b90a80f9353bc12a5a5b8469502a8e5794a3c54a371c8880e094d500de695bb8"),
            },
            ["26.930.51102"] = {
                x86_64 = deb("26.930.51102", "amd64", "637c3c94bc50f8ee33a15e2e28ec7f92a787f0943e700efe111bc0bf0d4813b4"),
            },
            ["26.928.20755"] = {
                x86_64 = deb("26.928.20755", "amd64", "4586dc1a6c8698982ca859f86aaa16835f33832a09e24042dfa75571aa60d8d1"),
            },
            -- Revision 1: install() no longer keeps libqt5_shim.so and
            -- libqt6_shim.so (see there), and xim:qt5 / xim:qt-base left the
            -- deps. xlings replaces a payload of revision 0 on its next
            -- install, after which those two packages can be collected.
            ["26.924.22138"] = {
                x86_64 = deb("26.924.22138", "amd64", "ce3bb1aa82ccdfe3037ada2fd8d187796ea4a0d5ed031d0e4ec8adce8b7014e7"),
                revision = 1,
            },
            ["26.917.71314"] = {
                x86_64 = deb("26.917.71314", "amd64", "851ec28b65bde2ff1da9f37dcdf5b6e20a915c7568f8b2ce993c00428f018ae5"),
                revision = 1,
            },
            ["26.803.81509"] = {
                x86_64 = deb("26.803.81509", "amd64", "a9bf91a368f9f7c4eea38082a9fb8fb46b8d005b719a6d7715d2e5a1982c38eb"),
            },
            ["26.1021.22027"] = {
                x86_64 = {
                    url = "https://persistent.oaistatic.com/codex-app-prod/linux/deb/pool/main/c/chatgpt/chatgpt_26.1021.22027_amd64.deb",
                    sha256 = "eb0831c734f154f93f8ebcf0e17d118da0dea7dc1737dc61a1e71444375bf190",
                },
            },
            ["26.1111.21308"] = {
                x86_64 = {
                    url = "https://persistent.oaistatic.com/codex-app-prod/linux/deb/pool/main/c/chatgpt/chatgpt_26.1111.21308_amd64.deb",
                    sha256 = "4b443bc557350a1b193bc2f1bae207c9ea3c9fb5d94f7c94a5d3dbaa8b552352",
                },
            },
            ["26.1120.50957"] = {
                x86_64 = {
                    url = "https://persistent.oaistatic.com/codex-app-prod/linux/deb/pool/main/c/chatgpt/chatgpt_26.1120.50957_amd64.deb",
                    sha256 = "e8ab38df96d6070fd5d4582a606490637728243bb529e9edae19b3f0a6e664d2",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "26.1120.50957" },
            ["26.1103.41825"] = {
                aarch64 = {
                    url = "https://persistent.oaistatic.com/codex-app-prod/ChatGPT-darwin-arm64-26.1103.41825.zip",
                    sha256 = "0b30ce5cac787893bf574b549b1d32cf363f21302935538acd369c668df2fd1f",
                },
            },
            ["26.1103.32239"] = {
                aarch64 = {
                    url = "https://persistent.oaistatic.com/codex-app-prod/ChatGPT-darwin-arm64-26.1103.32239.zip",
                    sha256 = "68dabcb2dfee91d245e570c5cc45552c96f3eb719dedc98c907efa64197fa40d",
                },
            },
            ["26.1103.31037"] = {
                aarch64 = {
                    url = "https://persistent.oaistatic.com/codex-app-prod/ChatGPT-darwin-arm64-26.1103.31037.zip",
                    sha256 = "7bad147d40446192757dbfdd71e26529146823ade2bcc52b3d6e6525de816613",
                },
            },
            ["26.1029.70936"] = {
                aarch64 = {
                    url = "https://persistent.oaistatic.com/codex-app-prod/ChatGPT-darwin-arm64-26.1029.70936.zip",
                    sha256 = "2ccff80372ef1ff2afdb2c145b709b94bd5e3dfceb79a8439e1c9a7586573730",
                },
            },
            ["26.1029.61003"] = {
                aarch64 = {
                    url = "https://persistent.oaistatic.com/codex-app-prod/ChatGPT-darwin-arm64-26.1029.61003.zip",
                    sha256 = "43def98099e94837f07b976be98138251859ae58831d057d5483e8b20906a9a4",
                },
            },
            ["26.1023.51421"] = {
                aarch64 = {
                    url = "https://persistent.oaistatic.com/codex-app-prod/ChatGPT-darwin-arm64-26.1023.51421.zip",
                    sha256 = "7642b2ac2a7a0742f9a1800abba15eef83f77e69d893be79d6467cf21e5e1110",
                },
            },
            ["26.1023.50603"] = {
                aarch64 = {
                    url = "https://persistent.oaistatic.com/codex-app-prod/ChatGPT-darwin-arm64-26.1023.50603.zip",
                    sha256 = "abaef00360f1ac78b920e51d681feb030209663da3f2ed60a461fd227f5a6211",
                },
            },
            ["26.1021.31345"] = {
                aarch64 = {
                    url = "https://persistent.oaistatic.com/codex-app-prod/ChatGPT-darwin-arm64-26.1021.31345.zip",
                    sha256 = "2afcd58e0484a76479cca23174e085127a9d9e63466b75739eb6825a5ff613f4",
                },
            },
            ["26.1016.62342"] = {
                aarch64 = {
                    url = "https://persistent.oaistatic.com/codex-app-prod/ChatGPT-darwin-arm64-26.1016.62342.zip",
                    sha256 = "b3e8d80bb5ad4f6234216f81e615dbbf043bd9af3774e9fca8be58ee4d0df317",
                },
            },
            ["26.1016.61520"] = mac("26.1016.61520", "ad716ab23102cf9ccce5cc17efc8d130385f4fb8a98c71024544cbb043fc98f1"),
            ["26.1016.51333"] = mac("26.1016.51333", "225d979942d8bc6923399885676e235ad5283154f2f3ceb69bb59d8986732f68"),
            ["26.1013.40934"] = mac("26.1013.40934", "14389c9e9bd7871a31e380089f8bc54e07c627050f676ecdaa567b26929f7a1b"),
            ["26.1013.31256"] = mac("26.1013.31256", "5c75de21199a2637a2f1f648086cf1105565eecae89ac0e58cf151a1b16c703c"),
            ["26.1007.71326"] = mac("26.1007.71326", "8a06889bdb5a7f2e08063f9d65dd43d06c223d9b5e15fa12cdc76ad5f07da973"),
            ["26.1007.21159"] = mac("26.1007.21159", "7a12eecaba6e0119e347517c499df006a501a7cc20402fba02b03de407142918"),
            ["26.1002.52244"] = mac("26.1002.52244", "3f186fd6d8ac126e9d66936cefcfbe116400e0f19f39ae167e25170230b854c5"),
            ["26.930.61225"] = mac("26.930.61225", "3c867005268034704e87525c8f3187f0529b8a32563bf292be97d7337fb6f342"),
            ["26.930.51102"] = mac("26.930.51102", "7001df293fd478b2a4e2d8b5f4ea3aae43a2e21d168960256b2f31ac4ee43f6f"),
            ["26.928.20755"] = mac("26.928.20755", "ac129ebf2e908696dce449e33592edc16b90b173f454227148dd10df9d8ec100"),
            ["26.924.22138"] = mac("26.924.22138", "7cf9569b116a32af61a6ab4e9979466774b6dc8e9dbcf70264596a1ae2dfd57d"),
            ["26.917.71314"] = mac("26.917.71314", "e3f436f729295bdb72b9acc9115bbf767a1fda7d081f2f83de84f70b93fdca9c"),
            ["26.803.81509"] = mac("26.803.81509", "34c7e629678ad5d63a639ec694a5b83b85f4e1bd7c21ee2abcfefbb041095b9c"),
            ["26.803.61601"] = mac("26.803.61601", "d96e2fc6d3ecfd7889cfa82827f431a99540028c6a5bf551dc06e569006db600"),
            ["26.803.41515"] = mac("26.803.41515", "8abd46bf063bc27cbadcbc2863007ac44365b13a23ede17ceaee81fb9eeaeb9a"),
            ["26.730.61639"] = mac("26.730.61639", "da88c8a15eab1ddc8efdf50182d4aca7468d995193d952c344a4d10d38c45871"),
            ["26.727.51351"] = mac("26.727.51351", "8f3fc87e634332fddc711e5221eb2af554f5f6ecb04e6a69b3d10e01f4f196c8"),
            ["26.1021.22027"] = {
                aarch64 = {
                    url = "https://persistent.oaistatic.com/codex-app-prod/ChatGPT-darwin-arm64-26.1021.22027.zip",
                    sha256 = "cee1af5279d701c947dfe06d27eaf180e217a4392d117eb86f2f11a8141ce60e",
                },
            },
            ["26.1111.21308"] = {
                aarch64 = {
                    url = "https://persistent.oaistatic.com/codex-app-prod/ChatGPT-darwin-arm64-26.1111.21308.zip",
                    sha256 = "8186e39bb166199f648979c7e26c14891908905da3f454b8e6fc2c23a739bae7",
                },
            },
            ["26.1120.50957"] = {
                aarch64 = {
                    url = "https://persistent.oaistatic.com/codex-app-prod/ChatGPT-darwin-arm64-26.1120.50957.zip",
                    sha256 = "2c16671fcaad5291a2f6be135e1282961d5342639c3db55514a1af1a881dde6f",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.libxpkg.json")
import("xim.libxpkg.elfpatch")
import("xim.libxpkg.fs")
import("xim.pkgindex.graphics")

local function quote(s)
    return "'" .. s:gsub("'", "'\\''") .. "'"
end

local function apparmor_profile(dir)
    return dir .. "/share/apparmor/xlings-chatgpt"
end

-- `chatgpt` on Linux. Where the host restricts unprivileged user namespaces
-- and this version's profile is not loaded, Chromium's sandbox cannot start
-- and ChatGPT dies with "No usable sandbox!". Running it is the first moment
-- a user sees anything (hook output is not shown), so the launcher says what
-- to do there instead: load the profile (root), or run with --no-sandbox.
-- It only prints the choice; an explicit --no-sandbox is the user's call.
local LAUNCHER = [==[#!/bin/sh
app=%s
profile=%s
source=%s
case " $* " in *" --no-sandbox "*) exec "$app/ChatGPT" "$@" ;; esac
if [ "$(cat /proc/sys/kernel/apparmor_restrict_unprivileged_userns 2>/dev/null)" = 1 ] &&
   ! grep -qsx "$profile" /sys/kernel/security/apparmor/policy/profiles/*/name; then
    cat >&2 <<EOF
chatgpt: Chromium's sandbox cannot start on this host.

The kernel lets a program create the user namespaces the sandbox needs only
under an AppArmor profile (kernel.apparmor_restrict_unprivileged_userns=1),
and none is loaded for this install. Either:

1. Load the profile once. Needs root; the sandbox stays on. It grants user
   namespaces to this ChatGPT executable and nothing else:

$(sed 's/^/       | /' "$source")

   Run:

       sudo install -m 0644 '$source' /etc/apparmor.d/$profile
       sudo apparmor_parser -r /etc/apparmor.d/$profile
       chatgpt

   An upgrade installs a new path: repeat this for the new version.

2. Run without Chromium's sandbox. No root, but web content is not isolated
   from the rest of the app:

       chatgpt --no-sandbox

EOF
    exit 1
fi
exec "$app/ChatGPT" "$@"
]==]

-- True for an x86_64 ELF that the dynamic loader has to resolve: it asks for
-- an interpreter (PT_INTERP) or names a library (DT_NEEDED). The app also
-- ships statically linked helpers -- the codex app-server,
-- codex-code-mode-host, node_repl, rg, tectonic -- which do neither, and
-- prebuilt native modules for other architectures, which this loader cannot
-- serve either way.
local function dynamic_elf(file)
    local f = io.open(file, "rb")
    if not f then return false end
    local h = f:read(64)
    if not h or #h < 64 or h:sub(1, 4) ~= "\127ELF" or h:byte(5) ~= 2
       or string.unpack("<I2", h, 0x13) ~= 62 then                  -- EM_X86_64
        f:close()
        return false
    end
    local phoff = string.unpack("<I8", h, 0x21)
    local phentsize, phnum = string.unpack("<I2I2", h, 0x37)
    f:seek("set", phoff)
    local ph = f:read(phentsize * phnum) or ""
    local dynamic = false
    for i = 0, phnum - 1 do
        local at = i * phentsize + 1
        if #ph < at + 39 then break end
        local ptype = string.unpack("<I4", ph, at)
        if ptype == 3 then f:close() return true end            -- PT_INTERP
        if ptype == 2 then                                       -- PT_DYNAMIC
            f:seek("set", string.unpack("<I8", ph, at + 8))
            local d = f:read(string.unpack("<I8", ph, at + 32)) or ""
            for j = 1, #d - 15, 16 do
                local tag = string.unpack("<i8", d, j)
                if tag == 0 then break end                       -- DT_NULL
                if tag == 1 then dynamic = true break end        -- DT_NEEDED
            end
        end
    end
    f:close()
    return dynamic
end

-- Stamp this payload's loader and dependency closure onto the dynamically
-- linked x86_64 ELF files only. Auto-elfpatch treats every ELF alike and
-- gives one without PT_INTERP an RPATH; on a static-pie that is corruption --
-- the helpers above dump core, the app-server with them, and the app stops at
-- "Organization settings could not be loaded". So this package takes its
-- patching over through the elfpatch interface, until auto-elfpatch skips
-- such files itself (openxlings/libxpkg#43).
local function patch_dynamic_elves(root)
    elfpatch.skip()
    -- glibc.lua exports this loader as exports.runtime.loader
    local loader = assert(pkginfo.resolved_dep("xim:glibc"), "xim:glibc is not resolved").install_dir
        .. "/lib64/ld-linux-x86-64.so.2"
    assert(os.isfile(loader), "no loader at " .. loader)
    local rpath = elfpatch.closure_lib_paths()
    local p = assert(io.popen("find " .. quote(root) .. " -type f"))
    for file in p:lines() do
        if dynamic_elf(file) then
            elfpatch.patch_elf_loader_rpath(file, { loader = loader, rpath = rpath })
        end
    end
    p:close()
end

function install()
    local dir = pkginfo.install_dir()
    local archive = pkginfo.install_file()
    local parent = assert(archive:match("^(.*)/[^/]+$"))
    local version = pkginfo.version()
    os.mkdir(dir)

    if archive:match("%.deb$") then
        local unpack = dir .. "/.unpack"
        local z = quote(assert(pkginfo.build_dep("7zip"), "xim:7zip (build dep) is not available").path .. "/7zz")
        os.tryrm(unpack)
        os.mkdir(unpack)
        -- ar -> xz -> tar as one stream: the 1.5 GiB data.tar never lands on
        -- disk, and only the application directory is written out.
        system.exec(z .. " e -so -tAr " .. quote(archive) .. " data.tar.xz | "
            .. z .. " x -si -txz -so | "
            .. z .. " x -si -ttar -y -o" .. quote(unpack) .. " './usr/lib/chatgpt/*' >/dev/null")
        local app = unpack .. "/usr/lib/chatgpt"
        local metadata = json.loadfile(app .. "/resources/linux-package-metadata.json")
        assert(metadata.version == version, "ChatGPT archive version mismatch")
        assert(os.isfile(app .. "/ChatGPT"), "ChatGPT executable is missing")
        assert(os.isfile(app .. "/resources/app.asar"), "ChatGPT app.asar is missing")
        os.tryrm(dir .. "/app")
        os.mv(app, dir .. "/app")
        os.tryrm(unpack)
        -- Chromium's Qt UI integration. ChatGPT dlopens libqt%d_shim.so only
        -- on KDE (version from KDE_SESSION_VERSION) or with --ui-toolkit=qt;
        -- everywhere else it uses GTK, and gtk3 is already a DT_NEEDED of
        -- ChatGPT. Without the shims a KDE session or that flag falls back to
        -- GTK. Keeping them meant declaring xim:qt5 and xim:qt-base: ten
        -- packages and ~620 MB in every install's closure, for a theme.
        os.tryrm(dir .. "/app/libqt5_shim.so")
        os.tryrm(dir .. "/app/libqt6_shim.so")
        patch_dynamic_elves(dir .. "/app")
        -- The deb's postinst loads an AppArmor profile that grants user
        -- namespaces to /usr/lib/chatgpt/ChatGPT, which Chromium's sandbox
        -- needs on hosts that restrict them (Ubuntu 23.10+). The same profile
        -- for this path; loading it needs root, so it is the user's step
        -- (.agents/docs/chatgpt.md).
        os.mkdir(dir .. "/share/apparmor")
        local f = assert(io.open(apparmor_profile(dir), "w"))
        f:write("abi <abi/4.0>,\ninclude <tunables/global>\n\n",
                "profile xlings-chatgpt-", version, " \"", dir, "/app/ChatGPT\" flags=(unconfined) {\n",
                "  userns,\n}\n")
        f:close()
        os.mkdir(dir .. "/bin")
        local launcher = dir .. "/bin/chatgpt"
        f = assert(io.open(launcher, "w"))
        f:write(string.format(LAUNCHER, quote(dir .. "/app"), "xlings-chatgpt-" .. version,
                              quote(apparmor_profile(dir))))
        f:close()
        fs.chmod(launcher, "0755")
    elseif archive:match("%.zip$") then
        local app = parent .. "/ChatGPT.app"
        system.exec("test \"$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' " ..
            quote(app .. "/Contents/Info.plist") .. ")\" = " .. quote(version))
        system.exec("/usr/bin/codesign --verify --deep --strict " .. quote(app))
        os.tryrm(dir .. "/ChatGPT.app")
        os.mv(app, dir .. "/ChatGPT.app")
    else
        error("Unsupported ChatGPT archive")
    end

    return os.isfile(dir .. "/bin/chatgpt") or os.isfile(dir .. "/ChatGPT.app/Contents/MacOS/ChatGPT")
end

function config()
    local dir = pkginfo.install_dir()
    local bindir, alias = dir .. "/bin", "chatgpt"
    local envs = { CODEX_SPARKLE_ENABLED = "false" }
    if os.isfile(dir .. "/ChatGPT.app/Contents/MacOS/ChatGPT") then
        bindir, alias = dir .. "/ChatGPT.app/Contents/MacOS", "ChatGPT"
    else
        -- XDG_DATA_DIRS among these reaches <subos>/share, where gtk3
        -- places its compiled GSettings schemas
        envs = graphics.consumer_envs()
        envs.CODEX_SPARKLE_ENABLED = "false"
    end
    -- The updater switch reaches this app and its children only
    xvm.add("chatgpt", {
        bindir = bindir,
        alias = alias,
        envs = envs,
    })
    return true
end

function uninstall()
    xvm.remove("chatgpt")
    return true
end
