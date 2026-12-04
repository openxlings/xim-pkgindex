-- Official release archives are flat: feroxbuster, or feroxbuster.exe.
-- Linux x64 is static; Linux ARM64 needs glibc >= 2.18 and libgcc_s.so.1.
-- Windows x64 imports VCRUNTIME140.dll; deploy xim:vcruntime app-locally.
package = {
    spec = "2",
    name = "feroxbuster",
    description = "Fast recursive web content discovery tool written in Rust",
    homepage = "https://epi052.github.io/feroxbuster-docs/",
    authors = {"epi"},
    licenses = {"MIT"},
    repo = "https://github.com/epi052/feroxbuster",
    docs = "https://epi052.github.io/feroxbuster-docs/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "network", "security"},
    keywords = {"feroxbuster", "content-discovery", "web", "rust"},
    programs = {"feroxbuster"},
    xvm_enable = true,
    xpm = {
        linux = {
            ["latest"] = { ref = "2.14.0" },
            ["2.14.0"] = {
                x86_64 = {
                    url = "https://github.com/epi052/feroxbuster/releases/download/v2.14.0/x86_64-linux-feroxbuster.tar.gz",
                    sha256 = "3ab2cefdb03af090bcf11c4b82bd85a7e8a2b4439237ac06993568eade28ee96",
                },
                aarch64 = {
                    url = "https://github.com/epi052/feroxbuster/releases/download/v2.14.0/aarch64-linux-feroxbuster.zip",
                    sha256 = "8b3c30a2baf249963331ac1f9417e44eeadc00774b127e2452786a4f32a9a7ea",
                },
            },
        },
        macosx = {
            source = "https://github.com/epi052/feroxbuster/releases/download/v${version}/${arch}-macos-feroxbuster.tar.gz",
            ["latest"] = { ref = "2.14.0" },
            ["2.14.0"] = { sha256 = {
                x86_64 = "4db372eb890351cee78ea10b2c14f6af2cb449dffe6ced12d98a10bfd8c74694",
                aarch64 = "17b10c356f724000741cf328101ad107fd8d0224c3db9828ad8986947c669717",
            } },
        },
        windows = {
            deps = { runtime = {"xim:vcruntime"} },
            source = "https://github.com/epi052/feroxbuster/releases/download/v${version}/${arch}-windows-feroxbuster.exe.zip",
            ["latest"] = { ref = "2.14.0" },
            ["2.14.0"] = { sha256 = {
                x86_64 = "a0619feef7de06e25bde4c67ae85227c16afb4d4df43bb57230205219536120a",
            } },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

local function required_files()
    if tostring(pkginfo.install_file()):lower():match("%.exe%.zip$") then
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                           "feroxbuster: xim:vcruntime payload directory is missing")
        local files = {"feroxbuster.exe"}
        local runtime_files = fs.files(crt .. "/bin")
        assert(#runtime_files > 0, "feroxbuster: xim:vcruntime file inventory is empty")
        for _, src in ipairs(runtime_files) do
            assert(os.isfile(src), "feroxbuster: runtime provider file is missing: " .. src)
            files[#files + 1] = assert(src:gsub("\\", "/"):match("([^/]+)$"))
        end
        return files, runtime_files
    end
    return {"feroxbuster"}
end

function installed()
    return payload.present(required_files())
end

function install()
    local files, runtime_files = required_files()
    local dir = pkginfo.install_dir()
    if runtime_files then
        payload.unpack{}
        for i, src in ipairs(runtime_files) do
            os.cp(src, dir .. "/" .. files[i + 1])
        end
    else
        -- libxpkg pre-extracts these flat POSIX tar/zip archives beside the download.
        local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
        local parent = archive:match("^(.*)/[^/]+$") or "."
        local exe = parent .. "/feroxbuster"
        assert(os.isfile(exe), "feroxbuster: extracted executable is missing: " .. exe)
        os.tryrm(dir)
        fs.mkdir_p(dir)
        os.mv(exe, dir .. "/feroxbuster")
        shell.exec({"chmod", "+x", dir .. "/feroxbuster"})
    end
    return payload.require(files)
end

function config()
    xvm.add("feroxbuster", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("feroxbuster")
    return true
end
