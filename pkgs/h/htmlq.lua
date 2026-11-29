-- Official mgdm/htmlq v0.4.0, x86_64 only. SHA256s were computed from all
-- three upstream release downloads (upstream publishes no checksum sidecars).
-- Linux needs glibc >=2.29 and libgcc_s; Windows imports VCRUNTIME140.dll.
-- The Darwin archive uses GNU sparse PAX metadata: re-extract with Apple's
-- /usr/bin/tar rather than relying on the framework's generic extractor.
-- Updates are maintained manually until all native archive paths pass CI.
package = {
    spec = "2",
    name = "htmlq",
    description = "Extract HTML with CSS selectors, like jq for HTML",
    homepage = "https://github.com/mgdm/htmlq",
    authors = {"Michael Maclean"},
    licenses = {"MIT"},
    repo = "https://github.com/mgdm/htmlq",
    docs = "https://github.com/mgdm/htmlq#usage",
    type = "package",
    archs = {"x86_64"},
    status = "stable",
    categories = {"cli", "tools"},
    keywords = {"html", "css", "selector", "scraping"},
    programs = {"htmlq"},
    xvm_enable = true,
    xpm = {
        linux = {
            source = "https://github.com/mgdm/htmlq/releases/download/v${version}/htmlq-x86_64-linux.tar.gz",
            deps = { runtime = {"xim:glibc@>=2.29", "xim:gcc-runtime@>=15.1.0"} },
            ["latest"] = { ref = "0.4.0" },
            ["0.4.0"] = {
                sha256 = { x86_64 = "4f63c8d9d835aa1f18f472da2eb5fc88295ede6aebcc7949fd428403707fc74a" },
            },
        },
        macosx = {
            source = "https://github.com/mgdm/htmlq/releases/download/v${version}/htmlq-x86_64-darwin.tar.gz",
            ["latest"] = { ref = "0.4.0" },
            ["0.4.0"] = {
                sha256 = { x86_64 = "2df22ac78faa315388855b1341974f84265f283ef409d2b40ce04f222513addf" },
            },
        },
        windows = {
            source = "https://github.com/mgdm/htmlq/releases/download/v${version}/htmlq-x86_64-windows.zip",
            deps = { runtime = {"xim:vcruntime"} },
            ["latest"] = { ref = "0.4.0" },
            ["0.4.0"] = {
                sha256 = { x86_64 = "58b9bb55279da2a58acd1465e0448cc9556e280f8208f60a5f669b2bd4617005" },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.selfcontain")
import("xim.pkgindex.shell")

local function required_files()
    if tostring(pkginfo.install_file()):match("%.zip$") then
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                           "htmlq: vcruntime dependency is unavailable")
        local runtime_files = fs.files(crt .. "/bin")
        assert(#runtime_files > 0, "htmlq: vcruntime file inventory is empty")
        local files = {"bin/htmlq.exe"}
        for _, source in ipairs(runtime_files) do
            assert(os.isfile(source), "htmlq: runtime provider file is missing: " .. source)
            local name = assert(source:gsub("\\", "/"):match("([^/]+)$"))
            files[#files + 1] = "bin/" .. name
        end
        return files, runtime_files
    end
    return {"bin/htmlq"}
end

function installed()
    return payload.present(required_files())
end

function install()
    local files, runtime_files = required_files()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local dir = pkginfo.install_dir()
    local windows = archive:match("%.zip$") ~= nil
    os.tryrm(dir)
    fs.mkdir_p(dir .. "/bin")
    if windows then
        -- A flat zip: the shared helper pins System32 tar, never MSYS tar.
        payload.unpack{}
        fs.mkdir_p(dir .. "/bin")
        os.mv(dir .. "/htmlq.exe", dir .. "/bin/htmlq.exe")
        for i, source in ipairs(runtime_files) do
            os.cp(source, dir .. "/" .. files[i + 1])
        end
    elseif archive:find("-darwin.tar.gz", 1, true) then
        -- Apple's bsdtar reconstructs the sparse file, including its real name.
        shell.exec({"/usr/bin/tar", "-xzf", archive, "-C", dir .. "/bin"})
    else
        local parent = assert(archive:match("^(.*)/[^/]+$"), "htmlq: archive has no parent")
        local source = parent .. "/htmlq"
        assert(os.isfile(source), "htmlq: extracted executable is missing beside " .. archive)
        os.mv(source, dir .. "/bin/htmlq")
    end
    payload.require(files)
    if not windows then
        shell.exec({"chmod", "+x", dir .. "/bin/htmlq"})
    end
    if archive:find("-linux.tar.gz", 1, true) then
        if type(selfcontain.seal) ~= "function" or not selfcontain.seal(dir, {"bin"}) then
            error("htmlq: runtime sealing is unavailable; run xlings self update")
        end
    end
    return true
end

function config()
    xvm.add("htmlq", { bindir = pkginfo.install_dir() .. "/bin" })
    return true
end

function uninstall()
    xvm.remove("htmlq")
    return true
end
