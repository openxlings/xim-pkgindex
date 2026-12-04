-- CLIProxyAPI command-line proxy/API package. The v8.1.11 release archives
-- were checked against upstream checksums.txt and inspected: tarballs contain
-- flat `cli-proxy-api`, LICENSE, README.md, README_CN.md and config.example.yaml;
-- Windows zips contain the same files plus cli-proxy-api.exe. The example config
-- is shipped for reference only; installation never writes user configuration
-- or starts the proxy.
--
-- Updates are manual: upstream checksums.txt uses versioned asset names, and
-- this package's update workflow requires reviewing the checksums, archive
-- layout, and executable contents for every release before advancing versions.

package = {
    spec = "2",

    name = "cliproxyapi",
    description = "API proxy for multiple AI providers and coding assistants",
    homepage = "https://github.com/router-for-me/CLIProxyAPI",
    authors = {"router-for-me contributors"},
    maintainers = {"router-for-me"},
    licenses = {"MIT"},
    repo = "https://github.com/router-for-me/CLIProxyAPI",
    docs = "https://github.com/router-for-me/CLIProxyAPI#readme",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "development", "tools"},
    keywords = {"cli-proxy-api", "proxy", "api", "openai", "claude", "gemini"},

    programs = {"cli-proxy-api"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/router-for-me/CLIProxyAPI/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/router-for-me/CLIProxyAPI/releases/download/${tag}/CLIProxyAPI_${version}_linux_amd64.tar.gz",
                            aarch64 = "https://github.com/router-for-me/CLIProxyAPI/releases/download/${tag}/CLIProxyAPI_${version}_linux_aarch64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/router-for-me/CLIProxyAPI/releases/download/${tag}/CLIProxyAPI_${version}_darwin_amd64.tar.gz",
                            aarch64 = "https://github.com/router-for-me/CLIProxyAPI/releases/download/${tag}/CLIProxyAPI_${version}_darwin_aarch64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/router-for-me/CLIProxyAPI/releases/download/${tag}/CLIProxyAPI_${version}_windows_amd64.zip",
                            aarch64 = "https://github.com/router-for-me/CLIProxyAPI/releases/download/${tag}/CLIProxyAPI_${version}_windows_aarch64.zip",
                        },
                    },
                },
            },
        },
    },


    xpm = {
        linux = {
            -- Upstream Linux builds dynamically link libc, libdl, libresolv and
            -- libpthread; measured GLIBC symbol floors are 2.3.2 (x86_64) and
            -- 2.17 (aarch64). The packaged glibc provides this runtime closure.
            deps = { runtime = { "xim:glibc@>=2.17" } },
            source = "https://github.com/router-for-me/CLIProxyAPI/releases/download/v${version}/CLIProxyAPI_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "8.1.11" },
            ["8.1.11"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "aarch64" },
                sha256 = {
                    x86_64 = "413014c2c65798a49ba4d2727c981da440fb856a8416ca92cd0a0b96aaa65af2",
                    aarch64 = "18ae208ace5df35ddf8ecfca82ef5dbf4aadedb02042ce4c836b5d7161934547",
                },
            },
        },
        macosx = {
            source = "https://github.com/router-for-me/CLIProxyAPI/releases/download/v${version}/CLIProxyAPI_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "8.1.11" },
            ["8.1.11"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "aarch64" },
                sha256 = {
                    x86_64 = "9ed9d7baa7ffa1adbfbd8805f276c1e35dc0f93616d26431ae5198ca6be18113",
                    aarch64 = "4994f1238622e926bc2434ae4491d5bcadc1153726bc389da638d915de7d6ae4",
                },
            },
        },
        windows = {
            source = "https://github.com/router-for-me/CLIProxyAPI/releases/download/v${version}/CLIProxyAPI_${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "8.1.11" },
            ["8.1.11"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "aarch64" },
                sha256 = {
                    x86_64 = "2b6d3d4e1cd219911cb55710a89d51c9b217e695e31726e9b224403640af1e7d",
                    aarch64 = "eded1d670364b2e0d29d57018714c5f0aebbc3972f20659f2d7932b99254f5ac",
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

local function required_files(binary)
    return {binary, "config.example.yaml", "LICENSE", "README.md"}
end

function installed()
    local dir = pkginfo.install_dir()
    local binary = os.isfile(dir .. "/cli-proxy-api.exe") and "cli-proxy-api.exe" or "cli-proxy-api"
    return payload.present(required_files(binary))
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    local dir = pkginfo.install_dir()
    local is_windows = archive:match("%.zip$") ~= nil
    local binary = is_windows and "cli-proxy-api.exe" or "cli-proxy-api"

    if is_windows then
        payload.unpack{}
    else
        local normalized = archive:gsub("\\", "/")
        local parent = normalized:match("^(.*)/[^/]+$") or "."
        for _, file in ipairs(required_files(binary)) do
            local source = parent .. "/" .. file
            if not os.isfile(source) then
                error("CLIProxyAPI release file not found in extraction directory: " .. source)
            end
        end

        os.tryrm(dir)
        fs.mkdir_p(dir)
        for _, file in ipairs(required_files(binary)) do
            os.mv(parent .. "/" .. file, dir .. "/" .. file)
        end
        system.exec(string.format([[chmod +x "%s"]], dir .. "/" .. binary))
    end

    payload.require(required_files(binary))
    return true
end

function config()
    xvm.add("cli-proxy-api", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("cli-proxy-api")
    return true
end
