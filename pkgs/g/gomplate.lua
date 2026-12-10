-- Official v5.3.1 assets are raw binaries, not archives. All five hashes match
-- checksums-v5.3.1_sha256.txt (whose paths have a build-time bin/ prefix).
-- Both Linux ELFs are static: no PT_INTERP or dynamic section / DT_NEEDED.
-- Upstream publishes no Windows arm64 binary; do not substitute amd64 there.
package = {
    spec = "2",
    name = "gomplate",
    description = "Go-template renderer with local and remote structured data sources",
    homepage = "https://gomplate.ca/",
    authors = {"Dave Henderson", "gomplate contributors"},
    licenses = {"MIT"},
    repo = "https://github.com/hairyhenderson/gomplate",
    docs = "https://docs.gomplate.ca/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "cli"},
    keywords = {"gomplate", "template", "json", "csv", "yaml"},
    programs = {"gomplate"},
    xvm_enable = true,
    ci = { mirror = true },

    -- Official GLOBAL assets only; no CN mirror has been verified.
    extensions = {
        autoupdate = {
            source = "https://github.com/hairyhenderson/gomplate/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/hairyhenderson/gomplate/releases/download/${tag}/gomplate_linux-amd64",
                        aarch64 = "https://github.com/hairyhenderson/gomplate/releases/download/${tag}/gomplate_linux-arm64",
                    },
                    macosx = {
                        x86_64 = "https://github.com/hairyhenderson/gomplate/releases/download/${tag}/gomplate_darwin-amd64",
                        aarch64 = "https://github.com/hairyhenderson/gomplate/releases/download/${tag}/gomplate_darwin-arm64",
                    },
                    windows = {
                        x86_64 = "https://github.com/hairyhenderson/gomplate/releases/download/${tag}/gomplate_windows-amd64.exe",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/hairyhenderson/gomplate/releases/download/v${version}/gomplate_linux-${arch_alias}",
            ["latest"] = { ref = "5.3.1" },
            ["5.3.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "2a618bfb02a54dd3c76d92ae4375ccc1f33eeb0545d6565ea7c3388359cb93f8",
                    aarch64 = "d00242bd08eda5badcea34491b392437237722e7d7e00f8ed05686124a43f61b",
                },
            },
        },
        macosx = {
            source = "https://github.com/hairyhenderson/gomplate/releases/download/v${version}/gomplate_darwin-${arch_alias}",
            ["latest"] = { ref = "5.3.1" },
            ["5.3.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "d4696f43b04a28ecdd920ad3a90889f979fdade4c437278eac081bf9cbbd52b6",
                    aarch64 = "5323cadb7db2c5b14e63e5d5196eaa0bb5d43a53d1fde7a69287f86949870720",
                },
            },
        },
        windows = {
            source = "https://github.com/hairyhenderson/gomplate/releases/download/v${version}/gomplate_windows-${arch_alias}.exe",
            ["latest"] = { ref = "5.3.1" },
            ["5.3.1"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "120e463152680fb26da7f59fa883f26298abd44ba754b3934c26d4cd8ae9ee7a",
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

local function binary_name()
    return os.getenv("OS") == "Windows_NT" and "gomplate.exe" or "gomplate"
end

function installed()
    return payload.present({ binary_name() })
end

function install()
    local source = pkginfo.install_file()
    if not os.isfile(source) then
        error("gomplate: missing raw executable " .. tostring(source))
    end
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    local target = dir .. "/" .. binary_name()
    os.cp(source, target)
    if binary_name() ~= "gomplate.exe" then
        system.exec('chmod 0755 "' .. target .. '"')
    end
    return payload.require({ binary_name() })
end

function config()
    xvm.add("gomplate", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("gomplate")
    return true
end
