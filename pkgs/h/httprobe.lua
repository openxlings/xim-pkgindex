package = {
    spec = "2",
    name = "httprobe",
    description = "Probe a list of domains for working HTTP and HTTPS servers",
    homepage = "https://github.com/tomnomnom/httprobe",
    repo = "https://github.com/tomnomnom/httprobe",
    docs = "https://github.com/tomnomnom/httprobe#readme",
    authors = {"Tom Hudson"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64"},
    status = "stable",
    categories = {"tools", "network"},
    keywords = {"httprobe", "http", "https", "probe"},
    programs = {"httprobe"},
    xvm_enable = true,
    -- v0.2 has only x86 binaries; hashes are measured from official assets.
    xpm = {
        linux = {
            source = "https://github.com/tomnomnom/httprobe/releases/download/v${version}/httprobe-linux-amd64-${version}.tgz",
            deps = { runtime = { "xim:glibc@>=2.44.3" } },
            ["latest"] = { ref = "0.2" },
            ["0.2"] = {
                sha256 = { x86_64 = "4a43ae3cb355c698b811f4ddf1da117ad215984a1187997deb41f89a5c5fff40" },
            },
        },
        macosx = {
            source = "https://github.com/tomnomnom/httprobe/releases/download/v${version}/httprobe-darwin-amd64-${version}.tgz",
            ["latest"] = { ref = "0.2" },
            ["0.2"] = {
                sha256 = { x86_64 = "316369f0d109aa086eb1a9c9ac4bf17e1a7e53118a5774eb88a2872b8946276a" },
            },
        },
        windows = {
            source = "https://github.com/tomnomnom/httprobe/releases/download/v${version}/httprobe-windows-amd64-${version}.zip",
            ["latest"] = { ref = "0.2" },
            ["0.2"] = {
                sha256 = { x86_64 = "f16baf121e6ac00584eb740da2e8179590ca9beb8970c4e3374224405c6b5989" },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.elfpatch")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

function installed()
    assert(type(payload.present) == "function", "httprobe requires the index payload module")
    return payload.present({ "httprobe" }) or payload.present({ "httprobe.exe" })
end

function install()
    assert(type(payload.require) == "function", "httprobe requires the index payload module")
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local parent = archive:match("^(.*)/[^/]+$") or "."
    local dir = pkginfo.install_dir()
    local windows = archive:match("%.zip$") ~= nil
    local exe = windows and "httprobe.exe" or "httprobe"
    -- Both tarballs are flat; the runtime extracts their binary beside the archive.
    if os.isfile(parent .. "/" .. exe) then
        os.tryrm(dir)
        fs.mkdir_p(dir)
        os.mv(parent .. "/" .. exe, dir .. "/" .. exe)
    elseif windows then
        payload.unpack{}
    else
        error("httprobe: extracted binary not found in " .. parent)
    end
    if not windows then
        system.exec(string.format('chmod +x "%s"', dir .. "/" .. exe))
    end
    if archive:find("httprobe-linux-", 1, true) then
        -- Like gron, preserve this old Go ELF's writable .dynamic segment:
        -- a full RPATH rewrite can move it into an RX LOAD and break startup.
        -- Managed glibc >=2.44.3 resolves its own libraries beside its loader.
        assert(type(elfpatch.skip) == "function" and type(elfpatch.set_interpreter) == "function",
            "httprobe requires elfpatch interpreter control; run xlings self update")
        elfpatch.skip()
        local exports = _RUNTIME and _RUNTIME.deps_exports
        assert(type(exports) == "table", "httprobe: no resolved runtime exports")
        local loader
        for _, runtime in pairs(exports) do
            if type(runtime) == "table" and type(runtime.loader) == "string" and runtime.loader ~= "" then
                assert(not loader or loader == runtime.loader, "httprobe: ambiguous runtime loader")
                loader = runtime.loader
            end
        end
        assert(loader and os.isfile(loader), "httprobe: managed glibc loader is missing")
        local result = elfpatch.set_interpreter(dir .. "/httprobe", loader)
        assert(type(result) == "table" and result.failed == 0 and result.patched == 1,
            "httprobe: managed glibc interpreter could not be set")
    end
    payload.require({ exe })
    return true
end

function config()
    xvm.add("httprobe", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("httprobe")
    return true
end
