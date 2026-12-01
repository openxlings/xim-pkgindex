package = {
    spec = "2",

    name = "nps",
    description = "TCP/UDP and HTTP tunneling proxy server with web administration",
    homepage = "https://github.com/ehang-io/nps",
    repo = "https://github.com/ehang-io/nps",
    docs = "https://ehang-io.github.io/nps/",
    maintainers = {"ehang-io"},
    licenses = {"GPL-3.0"},

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "proxy", "tools"},
    keywords = {"nps", "tunnel", "proxy", "tcp", "udp", "server"},
    programs = {"nps"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/ehang-io/nps/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/ehang-io/nps/releases/download/${tag}/linux_amd64_server.tar.gz",
                            aarch64 = "https://github.com/ehang-io/nps/releases/download/${tag}/linux_arm64_server.tar.gz",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/ehang-io/nps/releases/download/v${version}/linux_${arch_alias}_server.tar.gz",
            ["latest"] = { ref = "0.26.10" },
            ["0.26.10"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "1d68ea2c7d6916f63ddfac248582985ba54afd069893d5ba03949411d8e2cc5b",
                    aarch64 = "4fe6786d26914cdb10b7a05006653d3563d229a8fc0c7275aed25f65982035e5",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.log")

-- Unlike a single-file CLI, NPS needs its configuration, JSON state and web
-- assets beside the executable. The official server archives have no root dir.
local REQUIRED_FILES = {
    "nps",
    "conf/nps.conf",
    "conf/tasks.json",
    "conf/clients.json",
    "conf/hosts.json",
    "conf/server.key",
    "conf/server.pem",
    "web/views/public/layout.html",
    "web/views/login/index.html",
    "web/static/page/languages.xml",
    "web/static/js/jquery-3.4.1.min.js",
    "web/static/css/style.css",
    "web/static/webfonts/fa-solid-900.woff2",
}

function installed()
    local dir = pkginfo.install_dir()
    for _, file in ipairs(REQUIRED_FILES) do
        if not os.isfile(dir .. "/" .. file) then return false end
    end
    return true
end

function install()
    local archive = pkginfo.install_file():gsub("\\", "/")
    local source = archive:match("^(.*)/[^/]+$") or "."
    local dir = pkginfo.install_dir()
    os.mkdir(dir)
    for _, item in ipairs({"nps", "conf", "web"}) do
        os.mv(source .. "/" .. item, dir .. "/" .. item)
    end
    for _, file in ipairs(REQUIRED_FILES) do
        assert(os.isfile(dir .. "/" .. file), "NPS payload missing: " .. dir .. "/" .. file)
    end
    return true
end

function config()
    assert(installed(), "NPS executable or runtime data is missing from " .. pkginfo.install_dir())
    xvm.add("nps", { bindir = pkginfo.install_dir() })
    log.warn("NPS has not been started. Review credentials, bind addresses and ports in %s/conf/nps.conf before use.", pkginfo.install_dir())
    log.warn("Upstream NPS uses /etc/nps instead of its executable directory when /etc/nps already exists.")
    return true
end

-- xlings owns payload cleanup. Do not invoke NPS's host service installer or
-- uninstaller, create /etc/nps, or start a listening server from any hook.
function uninstall()
    xvm.remove("nps")
    return true
end
