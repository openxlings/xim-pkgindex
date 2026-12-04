package = {
    spec = "2",
    name = "hledger",
    description = "Fast, reliable plain-text double-entry accounting CLI",
    homepage = "https://hledger.org",
    repo = "https://github.com/hledgerorg/hledger",
    docs = "https://hledger.org/hledger.html",
    maintainers = {"Simon Michael"},
    licenses = {"GPL-3.0-or-later"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "finance"},
    keywords = {"accounting", "ledger", "finance", "cli"},
    programs = {"hledger"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/hledgerorg/hledger/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/hledgerorg/hledger/releases/download/${tag}/hledger-linux-x64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/hledgerorg/hledger/releases/download/${tag}/hledger-mac-x64.tar.gz",
                        aarch64 = "https://github.com/hledgerorg/hledger/releases/download/${tag}/hledger-mac-arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/hledgerorg/hledger/releases/download/${tag}/hledger-windows-x64.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/hledgerorg/hledger/releases/download/${version}/hledger-linux-x64.tar.gz",
            ["latest"] = { ref = "2.0" },
            ["2.0"] = {
                sha256 = { x86_64 = "59863ba8f20c9db697b152472a4f962322b62f368751a7ef9ba305ef77cffc70" },
            },
        },
        macosx = {
            source = "https://github.com/hledgerorg/hledger/releases/download/${version}/hledger-mac-${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.0" },
            ["2.0"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "a6cf8c3915baaf400e9c82b7abd5899640c4f2467b3f46e6d7a41c81be305981",
                    aarch64 = "0316f54817cef7a608bed8ef6a548930ccea0be5102339958c62e2f69d9b6bd2",
                },
            },
        },
        windows = {
            source = "https://github.com/hledgerorg/hledger/releases/download/${version}/hledger-windows-x64.zip",
            ["latest"] = { ref = "2.0" },
            ["2.0"] = {
                sha256 = { x86_64 = "6f75d41cc6ac560cb4661906d8af12f0c431ab30a122fb66bb482d369f0b4008" },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function executable()
    return os.getenv("OS") == "Windows_NT" and "hledger.exe" or "hledger"
end

function installed()
    for _, name in ipairs({"hledger-ui", "hledger-web"}) do
        if os.isfile(pkginfo.install_dir() .. "/" .. name)
            or os.isfile(pkginfo.install_dir() .. "/" .. name .. ".exe") then
            return false
        end
    end
    return payload.present{ executable() }
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local parent = archive:match("^(.*)/[^/]+$") or "."
    local exe = executable()
    if os.isfile(parent .. "/" .. exe) then
        -- POSIX archives are flat: take only the CLI, not the UI or web server.
        os.tryrm(pkginfo.install_dir())
        fs.mkdir_p(pkginfo.install_dir())
        os.mv(parent .. "/" .. exe, pkginfo.install_dir() .. "/" .. exe)
    else
        -- Windows leaves the flat zip intact; the helper selects System32 tar.
        payload.unpack{}
        os.tryrm(pkginfo.install_dir() .. "/hledger-ui.exe")
        os.tryrm(pkginfo.install_dir() .. "/hledger-web.exe")
    end
    return payload.require{ executable() }
end

function config()
    xvm.add("hledger", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("hledger")
    return true
end
