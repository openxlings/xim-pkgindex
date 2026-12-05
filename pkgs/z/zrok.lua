-- Official v2.0.11 archives contain zrok2[.exe], LICENSE, README.md and
-- CHANGELOG.md at their root; retain all four files. The package exposes both
-- zrok and the upstream zrok2 command. No account, environment or service is
-- created. Updates remain manual to review CLI and dynamic-loader changes.
-- Linux builds use glibc (amd64 requires GLIBC_2.28); use the managed loader
-- without rewriting Go's .dynamic/RPATH, following gron.lua.
package = {
    spec = "2",
    name = "zrok",
    description = "Secure peer-to-peer sharing and tunneling CLI powered by OpenZiti",
    homepage = "https://zrok.io",
    repo = "https://github.com/openziti/zrok",
    docs = "https://docs.zrok.io",
    authors = {"OpenZiti"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "network"},
    keywords = {"zrok", "zrok2", "openziti", "sharing", "tunnel"},
    programs = {"zrok", "zrok2"},
    xvm_enable = true,
    xpm = {
        linux = {
            source = "https://github.com/openziti/zrok/releases/download/v${version}/zrok_${version}_linux_${arch_alias}.tar.gz",
            deps = { runtime = { "xim:glibc@>=2.44.3" } },
            ["latest"] = { ref = "2.0.11" },
            ["2.0.11"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "4db2e2f0be382a9cdd415735520f7d0ac0715b799d54c922d7801cc35803dd8c",
                    aarch64 = "15a1a6f072ae17c8f23e91f26e615985be3398c35663e9d6bfad70586573318d",
                },
            },
        },
        macosx = {
            source = "https://github.com/openziti/zrok/releases/download/v${version}/zrok_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.0.11" },
            ["2.0.11"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "507de76f191400f95f9cc6a1ae429919ff1d7faac1607cf25b786a1b8332e63c",
                    aarch64 = "649e702c9f46064a0f486ffe5f8961d83ba6aa3a7f0c4a41bb3124cc439b9861",
                },
            },
        },
        windows = {
            source = "https://github.com/openziti/zrok/releases/download/v${version}/zrok_${version}_windows_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.0.11" },
            ["2.0.11"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = { x86_64 = "463b83f6d50a631af7ccd9e85eeb8206f7dea62e95f441dd5691590a0a8fb834" },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.elfpatch")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

local function files(exe)
    return {exe, "LICENSE", "README.md", "CHANGELOG.md"}
end

function installed()
    assert(type(payload.present) == "function", "zrok requires the index payload module")
    return payload.present(files("zrok2")) or payload.present(files("zrok2.exe"))
end

function install()
    assert(type(payload.require) == "function", "zrok requires the index payload module")
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local parent = archive:match("^(.*)/[^/]+$") or "."
    local dir = pkginfo.install_dir()
    local windows = archive:find("_windows_", 1, true) ~= nil
    local exe = windows and "zrok2.exe" or "zrok2"
    os.tryrm(dir)
    fs.mkdir_p(dir)
    -- libxpkg pre-extracts these flat tar.gz archives beside the download.
    -- Move only this archive's known files, never the shared download folder.
    for _, file in ipairs(files(exe)) do
        assert(os.isfile(parent .. "/" .. file), "zrok: missing extracted file " .. file)
        os.mv(parent .. "/" .. file, dir .. "/" .. file)
    end
    if not windows then shell.exec({"chmod", "+x", dir .. "/" .. exe}) end
    if archive:find("_linux_", 1, true) then
        assert(type(elfpatch.skip) == "function" and type(elfpatch.set_interpreter) == "function",
            "zrok requires elfpatch interpreter control; run xlings self update")
        elfpatch.skip()
        local exports = _RUNTIME and _RUNTIME.deps_exports
        assert(type(exports) == "table", "zrok: no resolved runtime exports")
        local loader
        for _, runtime in pairs(exports) do
            if type(runtime) == "table" and type(runtime.loader) == "string" and runtime.loader ~= "" then
                assert(not loader or loader == runtime.loader, "zrok: ambiguous runtime loader")
                loader = runtime.loader
            end
        end
        assert(loader and os.isfile(loader), "zrok: managed glibc loader is missing")
        local result = elfpatch.set_interpreter(dir .. "/" .. exe, loader)
        assert(type(result) == "table" and result.failed == 0 and result.patched == 1,
            "zrok: managed glibc interpreter could not be set")
    end
    return payload.require(files(exe))
end

function config()
    local exe = os.isfile(pkginfo.install_dir() .. "/zrok2.exe") and "zrok2.exe" or "zrok2"
    xvm.add("zrok", {bindir = pkginfo.install_dir(), alias = exe})
    xvm.add("zrok2", {bindir = pkginfo.install_dir(), alias = exe, binding = "zrok@" .. pkginfo.version()})
    return true
end

function uninstall()
    xvm.remove("zrok2")
    xvm.remove("zrok")
    return true
end
