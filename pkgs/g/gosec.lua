-- Official v2.30.0 flat tarballs: gosec[.exe], LICENSE.txt, README.md.
-- Verified 2026-12-04: downloaded bytes match upstream checksums and GitHub
-- asset digests. Linux is a static Go ELF; Windows is PE32+ x86-64.
-- Analysis invokes Go (upstream requires Go >= 1.25). The existing xim:go
-- recipe only reliably supplies x86_64 on Linux/Windows; do not advertise
-- macOS or ARM until that dependency has a correct matching resource matrix.
package = {
    spec = "2",
    name = "gosec",
    description = "Go security checker that inspects source code for security problems",
    homepage = "https://github.com/securego/gosec",
    authors = {"securego", "gosec contributors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/securego/gosec",
    docs = "https://github.com/securego/gosec#readme",
    type = "package",
    archs = {"x86_64"},
    status = "stable",
    categories = {"tools", "security"},
    keywords = {"go", "golang", "security", "sast", "static-analysis"},
    programs = {"gosec"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/securego/gosec/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/securego/gosec/releases/download/${tag}/gosec_${version}_linux_amd64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/securego/gosec/releases/download/${tag}/gosec_${version}_windows_amd64.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            deps = {"xim:go@>=1.25"},
            source = "https://github.com/securego/gosec/releases/download/v${version}/gosec_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.30.0" },
            ["2.30.0"] = {
                arch_alias = {x86_64 = "amd64"},
                sha256 = {x86_64 = "3fcce2c4e802ff4169217874602a7df355e9a37bcb6ffaa34b08f3d5f336cdfb"},
            },
        },
        windows = {
            deps = {"xim:go@>=1.25"},
            source = "https://github.com/securego/gosec/releases/download/v${version}/gosec_${version}_windows_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.30.0" },
            ["2.30.0"] = {
                arch_alias = {x86_64 = "amd64"},
                sha256 = {x86_64 = "503bdfe6155584f2497ef855846b66406bce5b574ce1a9c7a7bb171aff2caa02"},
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

local function windows()
    return os.getenv("OS") == "Windows_NT"
        or pkginfo.install_dir():match("^[A-Za-z]:") ~= nil
end

local function required_files()
    return {windows() and "gosec.exe" or "gosec", "LICENSE.txt", "README.md"}
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if not os.isfile(archive) then error("gosec: archive not found: " .. archive) end
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    -- These upstream tar.gz files have no wrapper directory. Extract only this
    -- archive into the clean payload, never move a shared runtime directory.
    if windows() then
        local root = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
        -- exec-quoting-ok: cmd.exe requires the first System32 executable token unquoted.
        system.exec(string.format('%s -xzf "%s" -C "%s"', root .. "\\System32\\tar.exe",
            winpath.native(archive), winpath.native(dir)))
    else
        shell.exec({"tar", "-xzf", archive, "-C", dir})
        shell.exec({"chmod", "+x", dir .. "/gosec"})
    end
    return payload.require(required_files())
end

function config()
    xvm.add("gosec", {bindir = pkginfo.install_dir()})
    return true
end

function uninstall()
    xvm.remove("gosec")
    return true
end
