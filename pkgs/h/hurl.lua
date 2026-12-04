-- Official Hurl 8.1.0 archives, verified against upstream SHA256 sidecars.
-- macOS uses only system dylibs; Windows keeps the upstream DLLs together and
-- copies xim:vcruntime DLLs app-locally. Linux is intentionally unsupported:
-- upstream GNU binaries need libcurl.so.4, for which this index has no provider.
package = {
    spec = "2",
    name = "hurl",
    description = "Run and test HTTP requests with plain text",
    homepage = "https://hurl.dev",
    authors = {"Orange-OpenSource"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/Orange-OpenSource/hurl",
    docs = "https://hurl.dev/docs/installation.html",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "network", "testing"},
    keywords = {"hurl", "http", "api", "testing", "curl"},
    programs = {"hurl", "hurlfmt"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/Orange-OpenSource/hurl/releases",
            resources = {
                GLOBAL = {
                    url = {
                        macosx = {
                            x86_64 = "https://github.com/Orange-OpenSource/hurl/releases/download/${tag}/hurl-${version}-x86_64-apple-darwin.tar.gz",
                            aarch64 = "https://github.com/Orange-OpenSource/hurl/releases/download/${tag}/hurl-${version}-aarch64-apple-darwin.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/Orange-OpenSource/hurl/releases/download/${tag}/hurl-${version}-x86_64-pc-windows-msvc.zip",
                        },
                    },
                    required = true,
                },
            },
        },
    },
    xpm = {
        macosx = {
            ["latest"] = { ref = "8.1.0" },
            ["8.1.0"] = {
                x86_64 = {
                    url = "https://github.com/Orange-OpenSource/hurl/releases/download/8.1.0/hurl-8.1.0-x86_64-apple-darwin.tar.gz",
                    sha256 = "54b1101ab2a8912b9ec5730981ed59900dc4d9de3cdd8bdd2d457df5258b961e",
                },
                aarch64 = {
                    url = "https://github.com/Orange-OpenSource/hurl/releases/download/8.1.0/hurl-8.1.0-aarch64-apple-darwin.tar.gz",
                    sha256 = "f5c6bf73172779e9d22b87249727d1c0ac232137f07df0c7d73b3ec4bcaa9f3b",
                },
            },
        },
        windows = {
            deps = { runtime = {"xim:vcruntime"} },
            ["latest"] = { ref = "8.1.0" },
            ["8.1.0"] = {
                x86_64 = {
                    url = "https://github.com/Orange-OpenSource/hurl/releases/download/8.1.0/hurl-8.1.0-x86_64-pc-windows-msvc.zip",
                    sha256 = "dd4eb70d966f37f872d5df9be3926ea18d97e9a93f216cd0875bf0db447d7798",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function windows_archive()
    return tostring(pkginfo.install_file()):lower():match("%.zip$") ~= nil
end

local function required_files()
    if not windows_archive() then
        return {"bin/hurl", "bin/hurlfmt"}
    end
    if type(pkginfo.dep_install_dir) ~= "function" then
        error("hurl: runtime dependency lookup is unavailable; run xlings self update")
    end
    local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                       "hurl: xim:vcruntime payload directory is missing")
    local files = {"hurl.exe", "hurlfmt.exe", "iconv-2.dll", "libcurl.dll",
                   "libxml2.dll", "nghttp2.dll", "z.dll"}
    local runtime_files = fs.files(crt .. "/bin")
    assert(#runtime_files > 0, "hurl: xim:vcruntime file inventory is empty")
    for _, src in ipairs(runtime_files) do
        assert(os.isfile(src), "hurl: runtime provider file is missing: " .. src)
        files[#files + 1] = assert(src:gsub("\\", "/"):match("([^/]+)$"))
    end
    return files, runtime_files
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    assert(archive ~= "", "hurl: install_file is empty")
    local files, runtime_files = required_files()
    if windows_archive() then
        -- The upstream ZIP is flat: preserve every bundled DLL beside both EXEs.
        payload.unpack{}
        local dir = pkginfo.install_dir()
        for _, src in ipairs(runtime_files) do
            local name = assert(src:gsub("\\", "/"):match("([^/]+)$"))
            os.cp(src, dir .. "/" .. name)
        end
    else
        local stem = assert(archive:gsub("\\", "/"):match("([^/]+)%.tar%.gz$"),
                            "hurl: expected an upstream tar.gz archive")
        payload.unpack{ extracted = stem, strip = 1 }
    end
    return payload.require(files)
end

function config()
    local dir = pkginfo.install_dir() .. (windows_archive() and "" or "/bin")
    xvm.add("hurl", { bindir = dir })
    xvm.add("hurlfmt", { bindir = dir })
    return true
end

function uninstall()
    xvm.remove("hurl")
    xvm.remove("hurlfmt")
    return true
end
