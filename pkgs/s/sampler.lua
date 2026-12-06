-- Official v1.1.0 raw binaries; upstream publishes neither SHA256 sidecars nor
-- GitHub asset digests. Hashes below are from the official release downloads.
-- Upstream ships amd64 only (including experimental Windows support).
-- Linux DT_NEEDED includes libasound.so.2 even when sound alerts are unused.
package = {
    spec = "2",
    name = "sampler",
    description = "Terminal dashboard for shell command visualization and alerting",
    homepage = "https://github.com/sqshq/sampler",
    repo = "https://github.com/sqshq/sampler",
    docs = "https://github.com/sqshq/sampler#usage",
    authors = {"Alexander Lukyanchikov and contributors"},
    licenses = {"GPL-3.0"},
    type = "package",
    archs = {"x86_64"},
    status = "stable",
    categories = {"tools", "monitoring"},
    keywords = {"sampler", "dashboard", "terminal", "monitoring", "tui"},
    programs = {"sampler"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/sqshq/sampler/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/sqshq/sampler/releases/download/${tag}/sampler-${version}-linux-amd64",
                    },
                    macosx = {
                        x86_64 = "https://github.com/sqshq/sampler/releases/download/${tag}/sampler-${version}-darwin-amd64",
                    },
                    windows = {
                        x86_64 = "https://github.com/sqshq/sampler/releases/download/${tag}/sampler-${version}-windows-amd64.exe",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/sqshq/sampler/releases/download/v${version}/sampler-${version}-linux-amd64",
            deps = {"xim:alsa-lib@1.2.11"},
            ["latest"] = { ref = "1.1.0" },
            ["1.1.0"] = {
                sha256 = { x86_64 = "16ebaa71be225d98801cfed6fcfca466002f604a2354a333029ba280c11601b4" },
            },
        },
        macosx = {
            source = "https://github.com/sqshq/sampler/releases/download/v${version}/sampler-${version}-darwin-amd64",
            ["latest"] = { ref = "1.1.0" },
            ["1.1.0"] = {
                sha256 = { x86_64 = "7b433cff2c4d63a4cc0f4d021278f6ab5e3d1d11efcc2f1e384a09cf2948e931" },
            },
        },
        windows = {
            source = "https://github.com/sqshq/sampler/releases/download/v${version}/sampler-${version}-windows-amd64.exe",
            ["latest"] = { ref = "1.1.0" },
            ["1.1.0"] = {
                sha256 = { x86_64 = "d3a129deff0e7e1161b293b19130ef174469d1331acb5b0bc0e2513be5b3a51b" },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

local function executable()
    return tostring(pkginfo.install_file()):lower():match("%.exe$") and "sampler.exe" or "sampler"
end

function installed()
    return payload.present{ executable() }
end

function install()
    local src = pkginfo.install_file()
    local dir = pkginfo.install_dir()
    local exe = executable()
    if not os.isfile(src) then
        error("sampler: downloaded binary is missing: " .. tostring(src))
    end
    fs.mkdir_p(dir)
    os.mv(src, dir .. "/" .. exe)
    payload.require{ exe }
    if exe == "sampler" then
        shell.exec({"chmod", "+x", dir .. "/" .. exe})
    end
    return true
end

function config()
    payload.require{ executable() }
    xvm.add("sampler", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("sampler")
    return true
end
