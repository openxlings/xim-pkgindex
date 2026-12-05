package = {
    spec = "3",

    name = "xdesk",
    description = "xdesk: the Luban OS desktop -- a compositor and shell over wlroots, workspaces on WuXian (an infinite plane), the GPU when there is one",

    homepage = "https://github.com/openxlings/xlings",
    repo = "https://github.com/openxlings/xlings",
    licenses = {"Apache-2.0"},

    type = "package",
    archs = {"x86_64"},
    status = "stable",
    categories = {"desktop", "wayland", "luban"},
    keywords = {"xdesk", "wayland", "compositor", "desktop", "wuxian", "workspaces", "tile", "luban"},

    -- The desktop of the desktop editions (xlings: Luban OS desktop part 2),
    -- released with xlings at the same date version (openxlings/xlings,
    -- tools/xdesk_release.sh; mirrored to xlings-res/xdesk). A glibc program:
    -- its wlroots libraries (libwayland, libdrm, libffi) are private, in
    -- libexec/lib -- not lib/, which an environment's projection would put
    -- beside its own Mesa -- and an install patches it onto the index's glibc
    -- and gcc-runtime with that directory on its RPATH. It is a session the
    -- freedesktop way (share/wayland-sessions: xdesk from 2026.10.19.2,
    -- xdesk-classic, xdesk-canvas, which speak opensal themselves); its
    -- profiles' defaults are data (share/xdesk/<profile>.ini), under a
    -- system's /etc/xdg/xdesk and a person's ~/.config/xdesk. Its terminal
    -- is foot (xim:labwc-desktop carries one, with fonts).
    --
    -- From 2026.10.21.1 it composes with GLES on a render node when the
    -- system's GPU can (pixman otherwise, and it says why): it links libEGL,
    -- libGLESv2 and libgbm, the graphics stack's (xim:graphics: glvnd and
    -- Mesa) -- on its RPATH through the deps below, and the stack's discovery
    -- on its shim (graphics.consumer_envs(), for that version on). One
    -- settings file, share/xdesk/xdesk.ini, for every session.
    programs = {"xdesk"},
    xvm_enable = true,

    xpm = {
        linux = {
            strip = 1,
            deps = {
                "xim:glibc@>=2.44",
                "xim:gcc-runtime",
                -- The GPU (2026.10.21.1): EGL, GLES and gbm, the graphics
                -- stack's -- lower bounds, the stack moves on its own.
                -- (25.0.7.3, the newest, has virgl: in a Luban machine the
                -- GPU is virtio-gpu, drawn on the host's -- WuXian §7.5; the
                -- desktop edition names it.)
                "xim:graphics@>=0.1",
                "xim:mesa@>=25",
                "xim:libglvnd@>=1.7.0.1",
            },
            ["latest"] = { ref = "2026.12.5.2" },
            ["2026.12.5.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "1bb109fa3f897e271e9f4b09b7b74cda4b5d3d82990d98ecc036dfa62dbb4d67",
                },
            },
            ["2026.12.5.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "fb47315465a69d92fbacb025366a1fdafe3f2314c536978e94f81525e19c21b9",
                },
            },
            ["2026.11.23.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "14533111727983ec9375e569705b2e484bb131acd684a22c94cc6134cc430f4b",
                },
            },
            ["2026.11.22.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "1a7660f84834291ce8c7d2ddf6ff365597c37382879c008dded2772053ce0f69",
                },
            },
            ["2026.11.21.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "fd239ada22c43d55520183b390d61dedcc67de38440e5477fd9ae68454f1c6ce",
                },
            },
            ["2026.11.16.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "dd7b987bd738f2c209e51851500ff729665f71537c3aa89c93ef26712b8d5fde",
                },
            },
            ["2026.10.26.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "ac6c7ecd53ce4b69d9ecd18d31dc403cd210c92b8ea3ed2bb991b0259e4e0887",
                },
            },
            ["2026.10.24.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "4e0ad5866bac6e72549948f7ec4d0af9fabd974d304d5a7504dd14e98aa7e97a",
                },
            },
            ["2026.10.24.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "873ca5f050cd1250471c2846b333481a66a799e3859df5a42b47805af74ea8ff",
                },
            },
            ["2026.10.24.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "11d5ded44ec37e90f56354fc0931dcb04d3592e87d01ca6fe1af7ea3aff0582b",
                },
            },
            ["2026.10.23.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "801332fa1e9e3843eae5bab314c450e2ad80a61ef60c9277c8de039579accbe4",
                },
            },
            ["2026.10.23.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "61abc77852ed0972dc431b4d74d22dd3e6c9fb5a752894ae34670daa8dc0353e",
                },
            },
            ["2026.10.22.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "ee043ee2499c4d2bad240b758f6b0afdd7b807cb0fb7a2e525b8d96a04c83924",
                },
            },
            ["2026.10.22.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "a8437add86877fec813309a3298e026db9997dbc26418096308cb255c45f8dff",
                },
            },
            ["2026.10.22.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "72647831e6054d961d63def549d8549a8710e735b400d10591a76df7893212ec",
                },
            },
            ["2026.10.22.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "225bac56f000f3f783efa082616f133953556cca8562169b594e7bfa63d88cb5",
                },
            },
            ["2026.10.21.4"] = {
                -- 1: its share/applications linked (the launchers' "settings";
                -- xlings design 2026-10-21 J9).
                revision = 1,
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "4544fb372a033b12bf07835371a5e9141fc501b3b540b789e7ae70150b5860ce",
                },
            },
            ["2026.10.21.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "b9b9be1cae1f3984967fd37545d011eb4ed9197050b7f2d21b1f2ad66ceec5d3",
                },
            },
            ["2026.10.21.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "c391e2e54c6dddac8e7f2fad142a5de5d954388757dbb9da51df6bfdb83551d4",
                },
            },
            ["2026.10.21.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "82d5dac77a184c11989768bc81055f2e3e57231e3eb2e369b7f7861ed2fd293c",
                },
            },
            ["2026.10.20.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "72e941bac125e67312cf0ad1ba86046d345e903665b1dfbb76ffdc2240a0e477",
                },
            },
            ["2026.10.20.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "ec0bfe648eb8681feb763fe94f898491ace5da134ef2bf94977331f581eaa24c",
                },
            },
            ["2026.10.20.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "f06214b30b79b7ff39d78018e55a2df9758d17db1d17e82cca17a36eb44f602c",
                },
            },
            ["2026.10.19.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "9fad63b96aa33f9d7d99d1850a5c2a83b9f63746351256f4f0801c2d8686d740",
                },
            },
            ["2026.10.19.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "1b510778b4c776db713387528a48e3e8f0d1cbff537c07b555c51b2514400098",
                },
            },
            ["2026.10.18.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "4fc067255c3d711f175fb5223c3193a0cd2f459515e47f9e7fa19bb5236c7f16",
                },
            },
            ["2026.10.17.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "349eba210386ac55e7978749a82add6c23f9e6774b9d136e7bf21b6dcfbd7962",
                },
            },
            ["2026.10.16.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "70ed24a0455300438c8fe7784100a5a1ae1a1a88da039de10c092b58177fe6ae",
                },
            },
            ["2026.10.16.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "d4d3f6f665ed89bbc6a88333348473b983ba63bb9ba443caab21cb90d5c6d13c",
                },
            },
            ["2026.10.15.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "68d3a5114dd2345b0c8cc9ef8872767409fe2244bb6bf909b01471b4a8a09d9d",
                },
            },
            ["2026.10.15.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "9d5e68ca172c09a60352165c09a572b24ff72cac5bd2fce6bc88bb6d8739d026",
                },
            },
            ["2026.10.15.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "705e0893a8043b1aefce39c4d389e8a7adf0cd18da10f4959d6a6cacc6555374",
                },
            },
            ["2026.10.15.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "1b2b22fd32bc7bd997111f7bd4c41d71d407be61783b45bff86df0841d1524cf",
                },
            },
            ["2026.10.13.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "10cf1abefaa72b8eaec2a9b7f9ae572c1941423e5b16290ec4117a0ba02ba380",
                },
            },
            ["2026.10.13.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "e9026a885e93e2b7d27e098956a74b977a697e7c981bbfd767c99516524ec6a8",
                },
            },
            ["2026.10.13.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "ac9b6aaf80db188f620ca6407d7e449ce6a17aeef1a70819bcc02f3878e8cf97",
                },
            },
            ["2026.10.13.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "24bb7e747f7235eb4eb16d045e3eea7a52aa56b8af97276a7d9894802c8ec6a9",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.elfpatch")
import("xim.libxpkg.fs")
import("xim.libxpkg.path")
import("xim.pkgindex.graphics")

-- The versions that link GLES (2026.10.21.1 on): their shim names the stack.
local function draws_with_gles()
    local v = pkginfo.version() or ""
    local y, m, d, n = v:match("^(%d+)%.(%d+)%.(%d+)%.(%d+)$")
    if not y then return false end
    return tonumber(y) * 1e6 + tonumber(m) * 1e4 + tonumber(d) * 1e2 + tonumber(n) >= 2026102101
end

local function have_stack()
    local mesa = pkginfo.dep_install_dir and pkginfo.dep_install_dir("xim:mesa") or nil
    return mesa and mesa ~= "" and fs.is_dir(path.join(mesa, "lib"))
end

function install()
    local dir = pkginfo.install_dir()
    -- glibc's loader, and the private libraries on the RPATH too.
    elfpatch.set({
        interp_from = "linux-x86_64-glibc",
        extra_rpath = { path.join(dir, "libexec", "lib") },
    })
    return fs.is_file(path.join(dir, "bin", "xdesk"))
       and fs.is_file(path.join(dir, "share", "wayland-sessions", "xdesk-classic.desktop"))
end

function config()
    local binding = package.name .. "@" .. pkginfo.version()
    -- The program is the package's own name: registered as it, the files bound to it.
    local node = { bindir = path.join(pkginfo.install_dir(), "bin") }
    if draws_with_gles() and have_stack() then node.envs = graphics.consumer_envs() end
    xvm.add("xdesk", node)
    -- The sessions, where a desktop's manager (and the Luban OS window)
    -- looks; the profiles' defaults, where xdesk does.
    if xvm.files then
        xvm.files{ src = "share/wayland-sessions", dst = "share/wayland-sessions", binding = binding }
        xvm.files{ src = "share/xdesk", dst = "share/xdesk", binding = binding }
        -- Its own applications (its settings), where every launcher looks (J9).
        if fs.is_dir(path.join(pkginfo.install_dir(), "share", "applications")) then
            xvm.files{ src = "share/applications", dst = "share/applications", binding = binding }
        end
    end
    return true
end

function uninstall()
    xvm.remove("xdesk")
    return true
end
