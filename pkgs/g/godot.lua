-- Godot Engine editor — official upstream prebuilt binaries.
--
-- Only the *standard* (non-Mono) builds are packaged. They are the
-- portable ones: the Mono/C# flavour additionally needs a matching .NET
-- SDK on the host, while the standard editor is a single self-contained
-- executable. Upstream ships no arch-suffixed variants of a given
-- platform beyond the ones mapped below.
--
-- URL shapes are irregular across platforms and arches
-- (`linux.x86_64` / `linux.arm64` / `win64` / `windows_arm64` /
-- `macos.universal`), so this recipe uses the V2 per-arch resource map
-- (Shape B) with an explicit `{GLOBAL, CN}` mirror table per asset
-- rather than a `${arch_alias}` template. The helper builders below keep
-- that from turning into 30 copy-pasted URLs.
--
-- GLOBAL = the authoritative upstream GitHub release.
-- CN     = gitcode.com/xlings-res/godot, a byte-identical copy of those
--          same assets (same filenames; tag drops the `-stable` suffix),
--          published so mainland-China installs don't go through
--          github.com. Both sides were verified against upstream
--          `SHA512-SUMS.txt` before the sha256 values here were recorded.
--
-- No `package.ci`: `version-check.py`'s `normalize_version()` only strips
-- a leading `v`, so godot's `4.7.1-stable` tags would be proposed as a
-- literal `4.7.1-stable` version key and never match the `4.7.1` keys
-- used here. The CN mirror is therefore refreshed by hand per release.

local _GODOT_GH = "https://github.com/godotengine/godot/releases/download"
local _GODOT_CN = "https://gitcode.com/xlings-res/godot/releases/download"

-- One asset -> its GLOBAL/CN mirror pair. Upstream tags are
-- `<ver>-stable`; the CN mirror tags are plain `<ver>`.
local function _res(ver, asset, sha256)
    return {
        url = {
            GLOBAL = string.format("%s/%s-stable/%s", _GODOT_GH, ver, asset),
            CN = string.format("%s/%s/%s", _GODOT_CN, ver, asset),
        },
        sha256 = sha256,
    }
end

local function _linux(ver, sha_x86_64, sha_aarch64)
    return {
        x86_64 = _res(ver, string.format("Godot_v%s-stable_linux.x86_64.zip", ver), sha_x86_64),
        aarch64 = _res(ver, string.format("Godot_v%s-stable_linux.arm64.zip", ver), sha_aarch64),
    }
end

local function _windows(ver, sha_x86_64, sha_aarch64)
    return {
        x86_64 = _res(ver, string.format("Godot_v%s-stable_win64.exe.zip", ver), sha_x86_64),
        aarch64 = _res(ver, string.format("Godot_v%s-stable_windows_arm64.exe.zip", ver), sha_aarch64),
    }
end

-- macOS ships a single universal (x86_64 + arm64) bundle, so both arch
-- keys intentionally resolve to the same asset and the same sha256.
local function _macosx(ver, sha)
    local asset = string.format("Godot_v%s-stable_macos.universal.zip", ver)
    return {
        x86_64 = _res(ver, asset, sha),
        aarch64 = _res(ver, asset, sha),
    }
end

package = {
    spec = "2",

    name = "godot",
    description = "Godot Engine - multi-platform 2D and 3D game engine (editor + headless export runner)",

    homepage = "https://godotengine.org",
    maintainers = {"Godot Engine contributors"},
    licenses = {"MIT"},
    repo = "https://github.com/godotengine/godot",
    docs = "https://docs.godotengine.org",

    -- xim pkg info
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"gamedev", "engine", "editor"},
    keywords = {"godot", "game-engine", "gdscript", "gdextension", "2d", "3d", "gamedev"},

    programs = {"godot"},
    xvm_enable = true,

    xpm = {
        linux = {
            -- Runtime deps. The official editor binary is dynamically
            -- linked (INTERP=/lib64/ld-linux-x86-64.so.2) against glibc
            -- only: NEEDED librt/libpthread/libdl/libm/libc, highest
            -- referenced symbol version GLIBC_2.28. Godot statically
            -- links its C++ runtime, so libstdc++/libgcc_s are NOT in
            -- NEEDED (same as griddycode.lua, itself a Godot build).
            --
            -- libfreetype.so.6 is dlopen'd unconditionally at startup
            -- for the editor's text rendering (fires before even
            -- `--version` prints), and freetype's font enumeration
            -- pulls in libexpat.so.1 via fontconfig -- both must be
            -- resolvable or the shim's very first line is a loader
            -- error. Neither is in DT_NEEDED (readelf -d), so the
            -- resolution rides on the RPATH xlings' predicate-driven
            -- elfpatch appends from each dep's exports.runtime.libdirs
            -- (see freetype.lua / expat.lua).
            --
            -- The remaining GUI libraries (libGL, libX11, libwayland,
            -- libXi, libXcursor, libXrandr, libxkbcommon, ...) are
            -- also dlopen'd but only after a real display server is
            -- required; `godot --headless` works without them.
            --
            -- WHAT THIS COMMENT USED TO SAY, AND WHY IT WAS WRONG
            --
            -- "Shipping a full X11/mesa/wayland stack via xim is infeasible
            -- (libGL drags in mesa+GPU drivers, and hardware acceleration must
            -- go through the host driver anyway)." Both halves have been
            -- falsified since:
            --
            --   * The stack exists -- twenty-two packages, mesa 25.0.7 with
            --     radeonsi/nouveau/zink/llvmpipe -- and it renders in a bwrap
            --     container with no /usr and no /lib at all.
            --   * Hardware acceleration does NOT have to go through a host
            --     libGL. The only half that must come from the host is the
            --     VENDOR (NVIDIA's `libGLX_nvidia`, WSL2's `libd3d12core`),
            --     which `graphics` brings in through a sentinel. The dispatch
            --     layer, the drivers and the X11 client libraries are ours.
            --
            -- Borrowing the host's Mesa is not merely unnecessary, it is the
            -- failure mode: the host's Mesa is built against the host's glibc
            -- and tracks it forever, so a bundled runtime eventually cannot
            -- load it. That is mcpp#352 (`GLIBC_2.43 not found`).
            --
            -- So: depend on `graphics`. The host-directory probe stays as a
            -- FALLBACK for a home that does not have the stack -- removing it
            -- would break every existing install of this package -- and
            -- config() prefers the stack when it is present.
            deps = {
                runtime = {
                    "xim:glibc@>=2.39",
                    "xim:freetype@2.13.2",
                    "xim:expat@2.6.2",
                    -- The GL/X11/wayland stack, and the driver bridge for
                    -- whatever GPU this host has. A lower bound, so this does
                    -- not pin the stack's version.
                    --
                    -- This was BARE while `graphics` was new: an `xim:` prefix
                    -- resolves from that namespace alone, so a package that
                    -- exists only under `local` cannot be depended on by its
                    -- own PR. `graphics` shipped in #540 and is published now,
                    -- and the exemption inverts once that happens -- a
                    -- published recipe that a PR also CHANGES exists under BOTH
                    -- namespaces, and the bare name is then ambiguous. So it
                    -- carries the prefix, like its three siblings above.
                    "xim:graphics@>=0.1",
                    -- config() asks for mesa's payload directly, so mesa is
                    -- declared directly. It used to ride in transitively
                    -- through `graphics` while the query said `mesa` -- and
                    -- the resolver only records a package's OWN declared
                    -- runtime deps, so there was never a record to find.
                    -- Before explicit dependency store roots a store scan
                    -- covered for that; after them the query returns nil,
                    -- `have_stack` goes false, and this package silently
                    -- falls back to the host's GL directories -- which is
                    -- mcpp#352, the exact failure the dependency above exists
                    -- to prevent, arriving with no diagnostic at all
                    -- (openxlings/xlings#524).
                    --
                    -- A lower bound, like `graphics`: this must not pin the
                    -- stack's version.
                    "xim:mesa@>=25",
                },
                -- config() invokes `patchelf --force-rpath` to flip the
                -- tag elfpatch stamps in (DT_RUNPATH -> DT_RPATH) so
                -- godot's dlopen'd libs actually see the patched path.
                -- Declaring it as a build dep makes install order
                -- deterministic instead of trusting patchelf to already
                -- be on the shim PATH by virtue of some other install.
                build = { "xim:patchelf@0.18.0" },
            },
            ["latest"] = { ref = "4.7.1" },
            ["4.7.1"] = _linux("4.7.1",
                "c7ff14fd28472c8d4f193043de30278dcf7e5241a1dcf7566b02e27addaa33ba",
                "8f527179cd4ae58b402fa265fe817dc505e5b6b14574f309efe57113be562ac1"),
            -- 4.6.x is kept alongside latest because Godot project files
            -- record a `config_version` and a 4.6 project opened by a 4.7
            -- editor is silently migrated. GDExtension consumers that
            -- pin a 4.6 API (e.g. github.com/FarnaHerry/mcpp-kaki) need
            -- `xvm use godot@4.6.3` to stay on the matching editor.
            ["4.6.3"] = _linux("4.6.3",
                "d0bc2113065e481c9c2c2b2c37daa4e8be3fe9e27f0ab9ab0b6096e9a37907f3",
                "90c70382eee1542904bf507b9bdc6e62a230ac73fd214bf3887a9e0a4d85aeed"),
            -- 4.5.x is the previous stable line; kept for projects that
            -- haven't migrated to the 4.6 config_version yet.
            ["4.5.2"] = _linux("4.5.2",
                "87f6e6be292929e363d15ed9052f277b2ba4e95ed994e1e099048097be2dfd03",
                "97ad6d1b74020bd591520e4f8810c6a07451af75eefa0932f57daeb805124618"),
        },
        windows = {
            ["latest"] = { ref = "4.7.1" },
            ["4.7.1"] = _windows("4.7.1",
                "c7a289051eaefb460b0106b60e9cd5bee0ef55fd102dcb2bed1eb356cf3d90a1",
                "d9cdf49102092a2b6db4c5929002628d16eca3d7226afca2b1d03431a0a1e64b"),
            ["4.6.3"] = _windows("4.6.3",
                "e39986a178d585ce7ac198fb8de6ea436366dc0cc00e594810c2e3e104c04b90",
                "d53b5b4c1d1e4f242d490a98a0da1b3579628e4d6f98a052542599862a96b10f"),
            ["4.5.2"] = _windows("4.5.2",
                "3766090865330ab2a0ed33594520394b711c620b1378f9223904faeef60f2f14",
                "cedd4cb614a1c5c51ad1cd983b5d43c37e8c545ab9b397720edb885c1bd57538"),
        },
        macosx = {
            ["latest"] = { ref = "4.7.1" },
            ["4.7.1"] = _macosx("4.7.1",
                "897cb7f9799796c717ae75f31446aed883dc92b1d6c3b33d893cc7843fff2fa9"),
            ["4.6.3"] = _macosx("4.6.3",
                "30630f3e9b11e10b35c1f90ba8814185dcec43fae1a48345159be7552c64bfe8"),
            ["4.5.2"] = _macosx("4.5.2",
                "2a3f35cf5813b0d26e3f4c15dabc5e7c58407fceec7bae5291740772f72d141a"),
        },
    },
}

import("xim.libxpkg.log")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.system")
import("xim.libxpkg.fs")
import("xim.pkgindex.hostlib")
import("xim.pkgindex.graphics")

-- Every asset is a .zip that expands into the hook cwd (the download
-- dir) with no wrapper directory:
--   linux   -> one ELF named exactly like the archive minus `.zip`,
--              e.g. `Godot_v4.7.1-stable_linux.x86_64`
--   windows -> `Godot_v4.7.1-stable_win64.exe` plus a `_console.exe`
--              sibling (the console subsystem build, the one that can
--              print to a terminal)
--   macosx  -> a signed `Godot.app/` bundle whose name carries neither
--              version nor arch
--
-- The linux/windows payload name embeds the arch token, and the hook
-- cannot ask for the host arch: `os.arch` is not bound in the xim hook
-- runtime and `_RUNTIME.arch` is empty for install hooks. Deriving the
-- name from `pkginfo.install_file()` (the archive we actually
-- downloaded) keeps the hook arch-agnostic.
local function _payload_stem()
    local file = pkginfo.install_file() or ""
    local base = file:match("[^/\\]+$") or ""
    return (base:gsub("%.zip$", ""))
end

local function _installed_exe()
    return path.join(pkginfo.install_dir(), os.host() == "windows" and "godot.exe" or "godot")
end

function install()
    -- Idempotent across xim engines: some stage the extracted payload
    -- into install_dir() before the hook runs, others leave it in the
    -- hook cwd. Never wipe install_dir before a replacement payload is
    -- confirmed, and never report success unless the binary landed --
    -- a bare `return true` gets stamped as installed and leaves
    -- dangling xvm shims over an empty directory.
    local exe = _installed_exe()
    if os.isfile(exe) then
        return true
    end

    os.tryrm(pkginfo.install_dir())
    os.mkdir(pkginfo.install_dir())

    if os.host() == "macosx" then
        -- Keep the bundle intact: Contents/Resources holds the editor
        -- icons/localisation and Contents/Info.plist drives the code
        -- signature. Expose the Mach-O through a symlink so xvm's
        -- bindir model finds a lowercase `godot`; macOS resolves the
        -- symlink before deriving the bundle path, so resources still
        -- load. (`symlink = true` on os.cp is the same idiom
        -- cc-switch.lua uses for its .app bundle.)
        os.mv("Godot.app", path.join(pkginfo.install_dir(), "Godot.app"))
        os.cp(path.join(pkginfo.install_dir(), "Godot.app", "Contents", "MacOS", "Godot"),
              exe, { force = true, symlink = true })
        return os.isfile(exe)
    end

    local stem = _payload_stem()

    if os.host() == "windows" then
        os.mv(stem, exe)
        local console = stem:gsub("%.exe$", "_console.exe")
        if os.isfile(console) then
            os.mv(console, path.join(pkginfo.install_dir(), "godot_console.exe"))
        end
        return os.isfile(exe)
    end

    os.mv(stem, exe)
    -- The zip stores the executable bit, but restoring it explicitly
    -- keeps the recipe correct on extractors that drop unix modes.
    fs.chmod(exe, "+x")
    return os.isfile(exe)
end

-- Where the host keeps its GUI stack.
--
-- Probing for libX11.so.6 -- the smallest indispensable GUI lib -- is enough to
-- pin the right dirs; whichever dir ships libX11 also ships
-- libwayland-client / libXi / libGL and friends.
--
-- The candidate list that used to be here is gone, and the reason is not
-- tidiness. It had no ELF-class check, so on a biarch host (Fedora/RHEL/SUSE,
-- where /usr/lib is the 32-BIT directory) a 32-bit libX11 would put a 32-bit
-- directory on a 64-bit binary's RPATH. This recipe happened to survive that
-- because /usr/lib64 was listed earlier and RPATH search order made the
-- 64-bit hit come first -- correct by accident, with nothing asserting it.
-- The same assumption in mcpp's compat.glx-runtime, where the loop overwrote
-- instead of ordering, is mcpp#352.
--
-- hostlib answers it the way the loader does: `ldconfig -p` first, ELF class
-- checked, first-wins. All 64-bit dirs are returned because RPATH is a list and
-- godot dlopens several libraries -- but every entry is now known to be 64-bit
-- rather than merely early.
local function _host_gui_libdirs()
    local dirs = hostlib.dirs_of("libX11.so.6")
    if #dirs == 0 then
        -- Said out loud, because the alternative is a godot that installs
        -- cleanly and dies at startup on libX11. A headless host is a legitimate
        -- state for the INSTALL, so this is not fatal.
        log.warn("no 64-bit libX11.so.6 on this host -- godot will not start "
                 .. "until a GUI stack is present (or `xlings install graphics`)")
    end
    return dirs
end

function config()
    -- xlings' predicate-driven elfpatch has already stamped the deps'
    -- libdirs onto godot's DT_RUNPATH by the time we get here.  Per
    -- ld.so(8), DT_RUNPATH is consulted only for DT_NEEDED entries --
    -- glibc's dlopen(3) implementation deliberately ignores it -- so
    -- godot's runtime dlopen of libfreetype.so.6 and libexpat.so.1
    -- would fall through to the system search path and fail (verified
    -- with LD_DEBUG=libs: the DT_NEEDED lookups honour the patched
    -- path, the dlopen ones do not).  DT_RPATH *is* searched for
    -- dlopen, so force-convert the entry.  --set-rpath preserves the
    -- exact path list; --force-rpath is what flips the tag from
    -- DT_RUNPATH to DT_RPATH.  `patchelf` is provided by the
    -- `xim:patchelf@0.18.0` build dep declared above.
    --
    -- Where the GL/X11 stack comes from, in preference order.
    --
    -- 1. OURS. `graphics` is a runtime dep, so elfpatch has already stamped
    --    mesa/libglvnd/libX11's payload libdirs onto godot's RUNPATH from their
    --    exports -- nothing to probe. The FALLBACK below is then not merely
    --    unnecessary, it is harmful: putting a host lib dir on the RPATH of a
    --    binary that runs on OUR loader is how the host's Mesa gets back in,
    --    and the host's Mesa is built against the host's glibc (mcpp#352).
    --
    -- 2. THE HOST, for a home that does not have the stack. xim's ld.so.cache
    --    is hermetic and does NOT see /lib/x86_64-linux-gnu et al., so the host
    --    directories are probed and appended. Kept because removing it would
    --    break every existing install of this package; a one-shot install-time
    --    snapshot, refreshed by `xlings remove godot && install godot`.
    --
    -- Which one applies is decided by asking whether mesa's payload is in this
    -- home -- the dependency resolver's own answer, not a second probe.
    if os.host() == "linux" then
        local exe = _installed_exe()
        local mesa_dir = pkginfo.dep_install_dir
                         and pkginfo.dep_install_dir("xim:mesa") or nil
        local have_stack = mesa_dir and mesa_dir ~= ""
                           and os.isdir(path.join(mesa_dir, "lib"))
        local host_dirs = have_stack and {} or _host_gui_libdirs()
        if have_stack then
            log.info("godot: GL comes from the xlings graphics stack; "
                     .. "not adding host library directories")
        end

        -- The `add` helper in the shell snippet dedupes: on a repeat
        -- install the host dirs from the previous run are still in
        -- the rpath, and blindly appending would grow it unboundedly.
        --
        -- The final `patchelf --output <tmp> ... && mv <tmp> <exe>`
        -- pattern is deliberate.  In-place `--set-rpath <exe>` fails
        -- with `patchelf: open: Text file busy` (ETXTBSY) when the
        -- user reinstalls while the editor is running -- Linux
        -- refuses to truncate a mapped, executing binary.  rename(2)
        -- unlinks the old inode; running processes keep their own
        -- reference and stay on the old bytes, while new invocations
        -- pick up the new file at the same path.
        --
        -- Iorunv / stdout capture aren't exposed to the xim hook
        -- runtime, so shell does the read/decide/write in one line.
        local add_lines = {}
        for _, d in ipairs(host_dirs) do
            table.insert(add_lines, string.format("add %q; ", d))
        end
        system.exec(string.format(
            "sh -c 'set -e; "
                .. "exe=%q; "
                .. "r=$(patchelf --print-rpath \"$exe\"); "
                .. "[ -z \"$r\" ] && exit 0; "
                .. "new=$r; "
                .. "add() { case \":$new:\" in *\":$1:\"*) ;; "
                    .. "*) new=$new:$1 ;; esac; }; "
                .. "%s"
                .. "if [ \"$new\" = \"$r\" ] "
                    .. "&& readelf -d \"$exe\" 2>/dev/null "
                    .. "| grep -q \"(RPATH)\"; then exit 0; fi; "
                .. "tmp=$exe.rpatch.$$; "
                .. "patchelf --output \"$tmp\" --force-rpath "
                    .. "--set-rpath \"$new\" \"$exe\"; "
                .. "mv \"$tmp\" \"$exe\"'",
            exe, table.concat(add_lines)
        ))
    end
    -- The discovery layer, carried by godot's OWN shim.
    --
    -- RPATH gets godot's libraries loaded; it cannot tell mesa which driver
    -- module to load or glvnd which vendors exist. Those are environment
    -- variables read by the user's process, and until now they existed only
    -- inside a `subos use` sub-shell -- so `xlings install godot && godot` in an
    -- ordinary terminal had the stack on RPATH and no way to find a driver.
    --
    -- Program scope, not shell scope: only godot and its children see these.
    -- The same choice Nix makes with `makeWrapper` and Snap with its
    -- `command-chain` wrapper, and the opposite of what nixGL does with
    -- LD_LIBRARY_PATH -- which the Nix ecosystem documents as breaking every
    -- other program the wrapped one launches.
    --
    -- Values are `${XLINGS_DYNAMIC_SUBOS_DIR}`-relative, so the shim resolves
    -- them against the ACTIVE subos at dispatch rather than the one that
    -- happened to be active at install.
    --
    -- Only when the stack is actually here: pointing LIBGL_DRIVERS_PATH at a
    -- subos directory that no package fills would make mesa fall back to
    -- software rendering with no diagnostic, which is worse than leaving the
    -- variable unset.
    local node = { bindir = pkginfo.install_dir() }
    local mesa_dir = pkginfo.dep_install_dir
                     and pkginfo.dep_install_dir("xim:mesa") or nil
    if mesa_dir and mesa_dir ~= "" and os.isdir(path.join(mesa_dir, "lib")) then
        node.envs = graphics.consumer_envs()
    end
    xvm.add("godot", node)
    return true
end

function uninstall()
    xvm.remove("godot")
    return true
end
