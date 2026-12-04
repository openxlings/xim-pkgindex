-- Official solidiquis/erdtree v3.1.2 assets, downloaded and SHA256-verified.
-- Linux musl executables are static; macOS archives use GNU sparse PAX entries
-- which native tar reconstructs as `erd`. Windows imports VCRUNTIME140.dll,
-- supplied app-locally by xim:vcruntime rather than modifying the host runtime.
package = {
    spec = "2",
    name = "erdtree",
    description = "A multithreaded, gitignore-aware filesystem and disk-usage tree utility",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "filesystem", "tools"},
    keywords = {"erdtree", "erd", "tree", "disk", "rust"},
    homepage = "https://github.com/solidiquis/erdtree",
    repo = "https://github.com/solidiquis/erdtree",
    docs = "https://github.com/solidiquis/erdtree#readme",
    authors = {"solidiquis"},
    licenses = {"MIT"},
    programs = {"erd"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/solidiquis/erdtree/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/solidiquis/erdtree/releases/download/${tag}/erd-v${version}-x86_64-unknown-linux-musl.tar.gz",
                        aarch64 = "https://github.com/solidiquis/erdtree/releases/download/${tag}/erd-v${version}-aarch64-unknown-linux-musl.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/solidiquis/erdtree/releases/download/${tag}/erd-v${version}-x86_64-apple-darwin.tar.gz",
                        aarch64 = "https://github.com/solidiquis/erdtree/releases/download/${tag}/erd-v${version}-aarch64-apple-darwin.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/solidiquis/erdtree/releases/download/${tag}/erd-v${version}-x86_64-pc-windows-msvc.exe",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/solidiquis/erdtree/releases/download/v${version}/erd-v${version}-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "3.1.2" },
            ["3.1.2"] = { sha256 = {
                x86_64 = "bfa4ebea71f59fdc175f67451c0b42b23a0cd2873ac44648857e14f0d3a78c98",
                aarch64 = "5ad6d70a7ba9636f80a724e669e7ffe9daf2370f8a3f6095e33779e166ced4c2",
            } },
        },
        macosx = {
            source = "https://github.com/solidiquis/erdtree/releases/download/v${version}/erd-v${version}-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "3.1.2" },
            ["3.1.2"] = { sha256 = {
                x86_64 = "ba817e64b09e2f2505c8ce71df941aa5d73046d5bebdff83b656541cdbead688",
                aarch64 = "58cda585024b437550eafec1a5c7fbdbc917153e3b2f09571637f941a48d265f",
            } },
        },
        windows = {
            deps = { runtime = {"xim:vcruntime"} },
            source = "https://github.com/solidiquis/erdtree/releases/download/v${version}/erd-v${version}-${arch}-pc-windows-msvc.exe",
            ["latest"] = { ref = "3.1.2" },
            ["3.1.2"] = { sha256 = {
                x86_64 = "df359e20e5a38384c27b98667d780c5bd5ab1ce4bac739a5fa9c5ed25511a0a1",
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
    if os.getenv("OS") == "Windows_NT" then
        local crt = pkginfo.dep_install_dir("xim:vcruntime")
        if not crt then return nil end
        local files = {"erd.exe"}
        -- The runtime provider owns the DLL set; never pin its filenames here.
        for _, dll in ipairs(fs.files(crt .. "/bin") or {}) do
            files[#files + 1] = dll:gsub("\\", "/"):match("([^/]+)$")
        end
        if #files == 1 then return nil end
        return files, crt
    end
    return {"erd"}
end

function installed()
    local files = required_files()
    return files ~= nil and payload.present(files)
end

function install()
    local archive = pkginfo.install_file()
    local dir = pkginfo.install_dir()
    local required, crt = required_files()
    if not required then error("erdtree: xim:vcruntime payload is missing or empty") end
    fs.mkdir_p(dir)
    if os.getenv("OS") == "Windows_NT" then
        os.cp(archive, dir .. "/erd.exe")
        for i = 2, #required do
            os.cp(crt .. "/bin/" .. required[i], dir .. "/" .. required[i])
        end
    else
        shell.exec({"tar", "-xzf", archive, "-C", dir})
        shell.exec({"chmod", "+x", dir .. "/erd"})
    end
    payload.require(required)
    return true
end

function config()
    xvm.add("erd", { bindir = pkginfo.install_dir() })
    xvm.add(package.name, { type = "group" })
    return true
end

function uninstall()
    xvm.remove("erd")
    xvm.remove(package.name)
    return true
end
