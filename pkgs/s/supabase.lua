-- Official v3.5.0 archives verified against checksums.txt. Linux needs only
-- glibc (including its loader); Windows imports only operating-system DLLs.
package = {
    spec = "2",
    name = "supabase",
    description = "Supabase CLI for local development and managing Supabase projects",
    type = "package",
    homepage = "https://supabase.com/docs/guides/cli",
    repo = "https://github.com/supabase/cli",
    docs = "https://supabase.com/docs/reference/cli/introduction",
    licenses = {"MIT"},
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "database", "development"},
    keywords = {"supabase", "postgres", "database"},
    programs = {"supabase"},
    xvm_enable = true,
    ci = { mirror = true },
    -- Manually maintained until the pinned updater's full release scan is verified.
    xpm = {
        linux = {
            source = "https://github.com/supabase/cli/releases/download/v${version}/supabase_${version}_linux_${arch_alias}.tar.gz",
            deps = { runtime = {"xim:glibc"} },
            ["latest"] = { ref = "3.5.0" },
            ["3.5.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "bde26c74b368a8f564e931fd2094c1549405ed62e047e42238eb8e38a9fa869c",
                    aarch64 = "d2f9dff3c7f26f90f886df4ea5d9c3db49a9695a4df9a43c3582542c8c5187b8",
                },
            },
        },
        macosx = {
            source = "https://github.com/supabase/cli/releases/download/v${version}/supabase_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "3.5.0" },
            ["3.5.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "1239c00fdbaab557e09d439806494c71344e42d0c1cca2664d0e75d9d9a7881b",
                    aarch64 = "cb2a3640d496c20ad376b4a7bae709c228ef22d95bd6860c9c250f0dd35ba282",
                },
            },
        },
        windows = {
            source = "https://github.com/supabase/cli/releases/download/v${version}/supabase_${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "3.5.0" },
            ["3.5.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "a02d6d50ebf7462fe6bf5b2e9c602e573ac4a3d98f7c86a2eb4177544b23f284",
                    aarch64 = "e77cf88b96f52b7a1559f70230bede524ed9964e4092ae3715a9cef56b27b4d8",
                },
            },
        },
    },
}

import("xim.libxpkg.elfpatch")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.fs")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

import("xim.pkgindex.shell")
local function required_files()
    return { tostring(pkginfo.install_file()):match("%.zip$") and "supabase.exe" or "supabase" }
end

function installed()
    if payload.present(required_files()) then return pkginfo.version() end
    return false
end

function install()
    local archive = tostring(pkginfo.install_file())
    if archive:match("%.zip$") then
        payload.unpack{}
    else
        os.tryrm(pkginfo.install_dir())
        fs.mkdir_p(pkginfo.install_dir())
        shell.exec({ "tar", "-xzf", archive, "-C", pkginfo.install_dir() })
        shell.exec({ "chmod", "+x", pkginfo.install_dir() .. "/supabase" })
    end
    if archive:match("_linux_") then
        -- Bun executables crash when patchelf grows .dynamic for an RPATH.
        -- Their only runtime libraries are glibc's; its loader finds them
        -- beside itself, so relocate only PT_INTERP (as in bun.lua).
        local loader
        for _, export in pairs((_RUNTIME and _RUNTIME.deps_exports) or {}) do
            if type(export) == "table" and export.loader and export.loader ~= "" then
                loader = export.loader
                break
            end
        end
        assert(loader, "supabase: missing glibc runtime loader")
        local result = elfpatch.set_interpreter(pkginfo.install_dir() .. "/supabase", loader)
        assert(result.failed == 0 and result.patched > 0, "supabase: cannot relocate interpreter")
        elfpatch.skip()
    end
    return payload.require(required_files())
end

function config()
    xvm.add("supabase", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("supabase")
    return true
end
