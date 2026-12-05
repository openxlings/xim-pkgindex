package = {
    spec = "2",
    name = "sqruff",
    description = "Fast SQL formatter and linter with support for multiple dialects",
    homepage = "https://github.com/quarylabs/sqruff",
    repo = "https://github.com/quarylabs/sqruff",
    docs = "https://docs.quary.dev/sqruff",
    authors = {"Quary Labs"},
    maintainers = {"https://github.com/quarylabs/sqruff/graphs/contributors"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "formatting", "database"},
    keywords = {"sql", "formatter", "linter", "sqruff"},
    programs = {"sqruff"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/quarylabs/sqruff/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/quarylabs/sqruff/releases/download/${tag}/sqruff-linux-x86_64-musl.tar.gz",
                        aarch64 = "https://github.com/quarylabs/sqruff/releases/download/${tag}/sqruff-linux-aarch64-musl.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/quarylabs/sqruff/releases/download/${tag}/sqruff-darwin-x86_64.tar.gz",
                        aarch64 = "https://github.com/quarylabs/sqruff/releases/download/${tag}/sqruff-darwin-aarch64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/quarylabs/sqruff/releases/download/${tag}/sqruff-windows-x86_64.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/quarylabs/sqruff/releases/download/v${version}/sqruff-linux-${arch}-musl.tar.gz",
            ["latest"] = { ref = "0.44.0" },
            ["0.44.0"] = { sha256 = {
                x86_64 = "3d0dd223770e99fb17199c16327bdf15bf238261a001815aa172f140817d7e9a",
                aarch64 = "51f7be35efb9585aafd9240323792bedef7e5bd3dd48bcc686c7b7b60be4cc32",
            } },
        },
        macosx = {
            source = "https://github.com/quarylabs/sqruff/releases/download/v${version}/sqruff-darwin-${arch}.tar.gz",
            ["latest"] = { ref = "0.44.0" },
            ["0.44.0"] = { sha256 = {
                x86_64 = "ebc6c05781c2144cf581549ee9288138401a9df94162117d0d96554c23dbc7a7",
                aarch64 = "a4246a192080b9d9d6ef3a747fce3cba4daed42da3c80a097670cd4ed4c4fa41",
            } },
        },
        windows = {
            -- The upstream MSVC executable imports these two CRT DLLs.
            deps = {"xim:vcruntime"},
            source = "https://github.com/quarylabs/sqruff/releases/download/v${version}/sqruff-windows-${arch}.zip",
            ["latest"] = { ref = "0.44.0" },
            ["0.44.0"] = { sha256 = {
                x86_64 = "cc560417978ef4f170a84449b68b92f9bdfc990041728c8d724bf98ecce8725d",
            } },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function windows_files()
    local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                       "sqruff: vcruntime dependency is missing")
    local sources = fs.files(crt .. "/bin") or {}
    assert(#sources > 0, "sqruff: vcruntime payload is empty")
    local required = {"sqruff.exe"}
    for _, source in ipairs(sources) do
        required[#required + 1] = source:gsub("\\", "/"):match("([^/]+)$")
    end
    return sources, required
end

function installed()
    if os.isfile(pkginfo.install_dir() .. "/sqruff.exe") then
        local _, required = windows_files()
        return payload.present(required)
    end
    return payload.present({"sqruff"})
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    local normalized = archive:gsub("\\", "/")
    local parent = normalized:match("^(.*)/[^/]+$") or "."
    local windows = normalized:match("%.zip$") ~= nil
    local exe = windows and "sqruff.exe" or "sqruff"

    -- All five upstream archives contain only a root-level executable.
    os.tryrm(dir)
    fs.mkdir_p(dir)
    if windows then
        payload.unpack{}
    elseif os.isfile(archive) then
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
    else
        os.mv(parent .. "/" .. exe, dir .. "/" .. exe)
    end

    local required = {"sqruff"}
    if windows then
        -- The runtime package owns its DLL manifest; deploy that complete set.
        local sources
        sources, required = windows_files()
        for _, source in ipairs(sources) do
            os.cp(source, dir)
        end
    else
        system.exec(string.format('chmod +x "%s/sqruff"', dir))
    end
    payload.require(required)
    return true
end

function config()
    xvm.add("sqruff", {bindir = pkginfo.install_dir()})
    return true
end

function uninstall()
    xvm.remove("sqruff")
    return true
end
