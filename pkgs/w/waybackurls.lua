package = {
    spec = "2",
    name = "waybackurls",
    description = "Fetch URLs recorded by the Wayback Machine for a domain",
    homepage = "https://github.com/tomnomnom/waybackurls",
    repo = "https://github.com/tomnomnom/waybackurls",
    docs = "https://github.com/tomnomnom/waybackurls#readme",
    maintainers = {"tomnomnom"},
    licenses = {"MIT"},

    type = "package",
    archs = {"x86_64"},
    status = "stable",
    categories = {"cli", "security", "web"},
    keywords = {"waybackurls", "wayback-machine", "urls", "recon"},
    programs = {"waybackurls"},
    xvm_enable = true,
    ci = { mirror = true },

    -- Only the upstream GLOBAL release is verified; no CN mirror is declared.
    extensions = {
        autoupdate = {
            source = "https://github.com/tomnomnom/waybackurls/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/tomnomnom/waybackurls/releases/download/${tag}/waybackurls-linux-amd64-${version}.tgz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/tomnomnom/waybackurls/releases/download/${tag}/waybackurls-darwin-amd64-${version}.tgz",
                        },
                        windows = {
                            x86_64 = "https://github.com/tomnomnom/waybackurls/releases/download/${tag}/waybackurls-windows-amd64-${version}.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/tomnomnom/waybackurls/releases/download/v${version}/waybackurls-linux-amd64-${version}.tgz",
            ["latest"] = { ref = "0.1.0" },
            ["0.1.0"] = {
                sha256 = { x86_64 = "884786132d11c8eb838fc88626dad96494207c79e436a72870a7d69f147500a6" },
            },
        },
        macosx = {
            source = "https://github.com/tomnomnom/waybackurls/releases/download/v${version}/waybackurls-darwin-amd64-${version}.tgz",
            ["latest"] = { ref = "0.1.0" },
            ["0.1.0"] = {
                sha256 = { x86_64 = "0ae11ae616ed497826be91604ed2e977299d8dd78431a1ebc42c5d9cfe438c6c" },
            },
        },
        windows = {
            source = "https://github.com/tomnomnom/waybackurls/releases/download/v${version}/waybackurls-windows-amd64-${version}.zip",
            ["latest"] = { ref = "0.1.0" },
            ["0.1.0"] = {
                sha256 = { x86_64 = "1b0d51d9d73c08b863fd15ef770524330bdf18ebbf5fb2c3a9d8e21c301e6729" },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    return { "waybackurls" }
end

function installed()
    return payload.present(required_files()) or payload.present({ "waybackurls.exe" })
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\\\", "/")
    local is_windows = archive:lower():match("%.zip$") ~= nil
    local dir = pkginfo.install_dir()
    if is_windows then
        payload.unpack()
        payload.require({ "waybackurls.exe" })
    else
        local runtime_dir = archive:match("^(.*)/[^/]+$")
        local src = (runtime_dir and runtime_dir .. "/" or "") .. "waybackurls"
        os.tryrm(dir)
        os.mkdir(dir)
        os.mv(src, dir .. "/waybackurls")
        payload.require({ "waybackurls" })
        system.exec(string.format([[chmod +x "%s"]], dir .. "/waybackurls"))
    end
    return true
end

function config()
    xvm.add("waybackurls", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("waybackurls")
    return true
end
