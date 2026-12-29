-- rqlite: upstream portable client/server archives, verified against GitHub
-- Release v10.8.0 asset digests and downloaded bytes on 2026-11-27.
-- Linux x86_64 and aarch64 are GNU ELF builds (libc/libm); both use the
-- declared glibc runtime with interpreter-only sealing: the managed loader
-- finds its libraries beside itself, and keeping the RPATH rewrite out of the
-- way preserves Go's 64 KiB-aligned segments.
-- The amd64-musl asset is dynamically linked too, not a static alternative.
-- Windows x86_64 is PE32+ and uses Windows' UCRT. No macOS or Windows ARM64
-- portable asset exists in this release. Linux also ships rqbench; retain it.
-- The v10.8.0 Windows shell omits release-version linker flags and reports
-- "Version 10, commit unknown, built on unknown". Its embedded Go module is
-- v10.8.0 at the same clean release commit as rqlited; tests pin its exact
-- upstream binary hash as well as exercising real SQL through the client.

package = {
    spec = "2",
    name = "rqlite",
    description = "Lightweight distributed relational database powered by SQLite",
    homepage = "https://rqlite.io",
    authors = {"Philip O'Toole", "rqlite contributors"},
    licenses = {"MIT"},
    repo = "https://github.com/rqlite/rqlite",
    docs = "https://rqlite.io/docs/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"database", "cli", "tools"},
    keywords = {"rqlite", "sqlite", "sql", "database", "raft"},
    programs = {"rqlite", "rqlited"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/rqlite/rqlite/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/rqlite/rqlite/releases/download/${tag}/rqlite-${tag}-linux-amd64.tar.gz",
                            aarch64 = "https://github.com/rqlite/rqlite/releases/download/${tag}/rqlite-${tag}-linux-arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/rqlite/rqlite/releases/download/${tag}/rqlite-${tag}-win64.zip",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = { GLOBAL = "https://github.com/rqlite/rqlite/releases/download/v${version}/rqlite-v${version}-linux-${arch_alias}.tar.gz",
 CN = "https://gitcode.com/xlings-res/rqlite/releases/download/${version}/rqlite-v${version}-linux-${arch_alias}.tar.gz", },
            deps = {
                runtime = { "xim:glibc@2.44.3" },
                -- Clients before libxpkg 0.0.73 set INTERP with patchelf: 0.19.3
                -- misplaces 64 KiB-aligned Go ELFs (moves the first LOAD to
                -- address 0), while 0.18.0 handles the interpreter-only edit.
                -- Newer clients write with their own ELF writer.
                build = { "xim:patchelf@0.18.0" },
            },
            ["latest"] = { ref = "10.8.1" },
            ["10.8.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "3bf0f1dba46b4d069ef3c49dc1fe1d1a05d5ad9d16d1de9daa4afea1f0203038",
                    aarch64 = "a26bb98755bb608cff457e3d0a2161bca42dbe8bc507a6373595c04d44d576f9",
                },
                -- floor: an older client's patchelf broke the aarch64 binaries.
                revision = 2,
                floor = 2,
            },
            ["10.8.1"] = {
                arch_alias = {
                    x86_64 = "amd64",
                    aarch64 = "arm64",
                },
                sha256 = {
                    x86_64 = "74071c12c41e7cbb83c844fcbcd2f1adde578bbb9549be0cf18c0a3616e8b4ea",
                    aarch64 = "18bde1ceea070016a50be6703f61bbdd89ddfd345fcd7f2f6f0ab57246e6fc27",
                },
            },
        },
        windows = {
            source = { GLOBAL = "https://github.com/rqlite/rqlite/releases/download/v${version}/rqlite-v${version}-win64.zip",
 CN = "https://gitcode.com/xlings-res/rqlite/releases/download/${version}/rqlite-v${version}-win64.zip", },
            ["latest"] = { ref = "10.8.1" },
            ["10.8.0"] = {
                sha256 = {
                    x86_64 = "a5da71daafe91b5dee72b03753f26b2871725dcc01a508a1fc5b3691e1f5ef07",
                },
                revision = 1,
            },
            ["10.8.1"] = {
                url = "https://github.com/rqlite/rqlite/releases/download/v10.8.1/rqlite-v10.8.1-win64.zip",
                sha256 = {
                    x86_64 = "f9bf02a273fb86b4ccc2fc51c2d64469b582a0b37f81eb06bdb1c6d0182c9c18",
                },
            },
        },
    },
}

import("xim.libxpkg.elfpatch")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files(windows)
    if windows then return { "rqlite.exe", "rqlited.exe" } end
    return { "rqlite", "rqlited", "rqbench" }
end

function installed()
    return payload.present(required_files(false)) or payload.present(required_files(true))
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local name = archive:match("([^/]+)$")
    local windows = archive:match("%.zip$") ~= nil
    payload.unpack({ extracted = name:gsub("%.tar%.gz$", ""):gsub("%.zip$", "") })
    if not windows then
        -- Go's arm64 ELFs use 64 KiB segment alignment; patchelf 0.19.3 breaks
        -- them on any interpreter growth (first LOAD moves to address 0). Like
        -- the other Go recipes, skip the automatic pass and point the
        -- executables at the managed glibc loader; its libc/libm sit beside it.
        assert(type(elfpatch.skip) == "function" and type(elfpatch.set_interpreter) == "function",
            "rqlite requires elfpatch interpreter control; run xlings self update")
        elfpatch.skip()
        local dir = pkginfo.install_dir()
        local exports = _RUNTIME and _RUNTIME.deps_exports
        assert(type(exports) == "table", "rqlite: no resolved runtime exports")
        local loader
        for _, runtime in pairs(exports) do
            if type(runtime) == "table" and type(runtime.loader) == "string"
                and runtime.loader ~= "" then
                assert(not loader or loader == runtime.loader, "rqlite: ambiguous runtime loader")
                loader = runtime.loader
            end
        end
        assert(loader and os.isfile(loader), "rqlite: managed glibc loader is missing")
        for _, exe in ipairs(required_files(false)) do
            local target = dir .. "/" .. exe
            if os.isfile(target) then
                local result = elfpatch.set_interpreter(target, loader)
                assert(type(result) == "table" and result.failed == 0 and result.patched == 1,
                    "rqlite: managed glibc interpreter could not be set for " .. exe)
            end
        end
    end
    return payload.require(required_files(windows))
end

function config()
    local dir = pkginfo.install_dir()
    xvm.add("rqlite", { bindir = dir })
    xvm.add("rqlited", { bindir = dir, binding = "rqlite@" .. pkginfo.version() })
    if os.isfile(dir .. "/rqbench") then
        xvm.add("rqbench", { bindir = dir, binding = "rqlite@" .. pkginfo.version() })
    end
    return true
end

function uninstall()
    -- xvm.add qualifies secondary-index keys; xvm.remove expects the stored key.
    local store = pkginfo.install_dir():gsub("\\", "/"):match("/([^/]+)/[^/]+/?$") or ""
    local namespace = store:match("^(.-)%-x%-")
    local version = pkginfo.version()
    if namespace and namespace ~= "" and namespace ~= "xim" then
        version = namespace .. ":" .. version
    end
    if os.isfile(pkginfo.install_dir() .. "/rqbench") then
        xvm.remove("rqbench", version)
    end
    xvm.remove("rqlited", version)
    xvm.remove("rqlite", version)
    return true
end
