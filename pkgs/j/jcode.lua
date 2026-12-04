-- Linux runtime baseline: x86_64 glibc >= 2.17; aarch64 glibc >= 2.39 and libgcc_s.
-- Windows ARM64 also imports VCRUNTIME140.dll, but xim:vcruntime has no ARM64 payload.
-- Keep that target undeclared until its runtime can be supplied without host installers.
package = {
    spec = "2",
    name = "jcode",
    description = "Rust coding agent CLI with multi-agent workflows and multiple model providers",
    type = "package",
    licenses = {"MIT"},
    repo = "https://github.com/1jehuang/jcode",
    homepage = "https://jcode.sh/",
    docs = "https://github.com/1jehuang/jcode/tree/main/docs",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"ai", "tools"},
    keywords = {"coding", "agent", "cli", "rust"},
    programs = {"jcode"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/1jehuang/jcode/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/1jehuang/jcode/releases/download/${tag}/jcode-linux-x86_64.tar.gz",
                        aarch64 = "https://github.com/1jehuang/jcode/releases/download/${tag}/jcode-linux-aarch64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/1jehuang/jcode/releases/download/${tag}/jcode-macos-x86_64.tar.gz",
                        aarch64 = "https://github.com/1jehuang/jcode/releases/download/${tag}/jcode-macos-aarch64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/1jehuang/jcode/releases/download/${tag}/jcode-windows-x86_64.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/1jehuang/jcode/releases/download/v${version}/jcode-linux-${arch}.tar.gz",
            ["latest"] = { ref = "1.4.0" },
            ["1.4.0"] = {
                sha256 = {
                    x86_64 = "59d8ab3ecdf70b8153f6fb6672fb0fcf1c5839d21fb0ff385a020e8d7f73a247",
                    aarch64 = "6bbbca23f3dfcb9a114a1afd3ab44f70b47dfe69aa4445ae6569baaac303fd97",
                },
            },
        },
        macosx = {
            source = "https://github.com/1jehuang/jcode/releases/download/v${version}/jcode-macos-${arch}.tar.gz",
            ["latest"] = { ref = "1.4.0" },
            ["1.4.0"] = {
                sha256 = {
                    x86_64 = "5467d84e01a3d21c9fba735625d3af0e860ed3c9d034e272a0f3df97d3520a45",
                    aarch64 = "72a78c88ec6607977ea5fd4dc51788374bcfb22e60c923d565168fa45dcd91ab",
                },
            },
        },
        windows = {
            deps = { runtime = {"xim:vcruntime"} },
            source = "https://github.com/1jehuang/jcode/releases/download/v${version}/jcode-windows-${arch}.tar.gz",
            ["latest"] = { ref = "1.4.0" },
            ["1.4.0"] = {
                sha256 = {
                    x86_64 = "dc493cbed292ba740c63baaa3a82df6460a7fedc92c9fa865ad9354a7b948dc3",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")
import("xim.pkgindex.winpath")

-- Official tarballs contain an architecture-named executable, not a directory.
-- Extract only this archive, preserving any future companion files in place.
function install()
    local archive = pkginfo.install_file()
    local dir = pkginfo.install_dir()
    local stem = archive:gsub("\\", "/"):match("([^/]+)%.tar%.gz$")
    if not stem then error("jcode: unsupported release archive: " .. archive) end
    if not os.isfile(archive) then error("jcode: missing release archive: " .. archive) end
    local windows = stem:match("^jcode%-windows%-") ~= nil
    os.tryrm(dir)
    fs.mkdir_p(dir)
    if windows then
        local root = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
        -- exec-quoting-ok: System32 tar avoids MSYS drive-letter parsing.
        system.exec(root .. "\\System32\\tar.exe -xzf " .. shell.quote(winpath.native(archive))
            .. " -C " .. shell.quote(winpath.native(dir)))
    else
        shell.exec({"tar", "-xzf", archive, "-C", dir})
    end
    local source = stem .. (windows and ".exe" or "")
    payload.require({source})
    -- The Linux x86_64 entrypoint is an upstream shell launcher for this ELF.
    if stem == "jcode-linux-x86_64" then payload.require({stem .. ".bin"}) end
    local executable = windows and "jcode.exe" or "jcode"
    os.mv(dir .. "/" .. source, dir .. "/" .. executable)
    if windows then
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                           "jcode: xim:vcruntime payload directory is missing")
        local runtime_files = fs.files(crt .. "/bin") or {}
        if #runtime_files == 0 then error("jcode: runtime provider has no DLLs: " .. crt) end
        local required = {}
        for _, dll in ipairs(runtime_files) do
            os.cp(dll, dir)
            required[#required + 1] = dll:gsub("\\", "/"):match("([^/]+)$")
        end
        payload.require(required)
    end
    payload.require({executable})
    if not windows then shell.exec({"chmod", "+x", dir .. "/jcode"}) end
    return true
end

function config()
    xvm.add("jcode", {
        bindir = pkginfo.install_dir(),
        -- Keep version management inside xlings; these apply to this program only.
        envs = { JCODE_CHECK_UPDATES = "false", JCODE_NO_AUTO_UPDATE = "1" },
    })
    return true
end

function uninstall()
    xvm.remove("jcode")
    return true
end
