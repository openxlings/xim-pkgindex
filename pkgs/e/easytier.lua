-- EasyTier v2.6.4 official portable archives; SHA256 values are the GitHub
-- release asset digests, verified against each downloaded archive.
-- Linux/macOS x86_64+aarch64 and Windows x86_64+arm64. The Windows ZIPs
-- include the upstream TUN/divert DLLs and drivers; this package only installs
-- them, and never creates a service, TUN, route, DNS or firewall rule.
package = {
    spec = "2",
    name = "easytier",
    description = "A simple, decentralized and secure network communication solution",
    homepage = "https://easytier.cn/",
    authors = {"EasyTier Authors"},
    maintainers = {"EasyTier"},
    licenses = {"LGPL-3.0"},
    repo = "https://github.com/EasyTier/EasyTier",
    docs = "https://easytier.cn/guide/introduction.html",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "tools"},
    keywords = {"easytier", "vpn", "overlay-network", "p2p"},
    programs = {"easytier-cli", "easytier-core"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/EasyTier/EasyTier/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/EasyTier/EasyTier/releases/download/${tag}/easytier-linux-x86_64-${tag}.zip",
                            aarch64 = "https://github.com/EasyTier/EasyTier/releases/download/${tag}/easytier-linux-aarch64-${tag}.zip",
                        },
                        macosx = {
                            x86_64 = "https://github.com/EasyTier/EasyTier/releases/download/${tag}/easytier-macos-x86_64-${tag}.zip",
                            aarch64 = "https://github.com/EasyTier/EasyTier/releases/download/${tag}/easytier-macos-aarch64-${tag}.zip",
                        },
                        windows = {
                            x86_64 = "https://github.com/EasyTier/EasyTier/releases/download/${tag}/easytier-windows-x86_64-${tag}.zip",
                            aarch64 = "https://github.com/EasyTier/EasyTier/releases/download/${tag}/easytier-windows-arm64-${tag}.zip",
                        },
                    },
                    required = true,
                },
            },
        },
    },

    xpm = {
        linux = {
            ["latest"] = { ref = "2.6.4" },
            ["2.6.4"] = {
                x86_64 = {
                    url = "https://github.com/EasyTier/EasyTier/releases/download/v2.6.4/easytier-linux-x86_64-v2.6.4.zip",
                    sha256 = "61b659eaedba658fa66fe47d17e1426cdd77e5d02fa15fed447bb4357c09dfd6",
                },
                aarch64 = {
                    url = "https://github.com/EasyTier/EasyTier/releases/download/v2.6.4/easytier-linux-aarch64-v2.6.4.zip",
                    sha256 = "f533ec25a7ea714e09f645615012200278058525795cc3bb690ff011aec1a70f",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "2.6.4" },
            ["2.6.4"] = {
                x86_64 = {
                    url = "https://github.com/EasyTier/EasyTier/releases/download/v2.6.4/easytier-macos-x86_64-v2.6.4.zip",
                    sha256 = "89fc28a6e6995259d76ce3f11775220e8a21c760e94df91a6a9db30a69b6982e",
                },
                aarch64 = {
                    url = "https://github.com/EasyTier/EasyTier/releases/download/v2.6.4/easytier-macos-aarch64-v2.6.4.zip",
                    sha256 = "4be1882d1aa36d31c1d6ba0596f2cf8a097e371f8da124212324b2e0f8df7e4b",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "2.6.4" },
            ["2.6.4"] = {
                x86_64 = {
                    url = "https://github.com/EasyTier/EasyTier/releases/download/v2.6.4/easytier-windows-x86_64-v2.6.4.zip",
                    sha256 = "27af91e270e554709b048bd32327fefd2dfce5062ae1e8701af7550c6f525f84",
                },
                aarch64 = {
                    url = "https://github.com/EasyTier/EasyTier/releases/download/v2.6.4/easytier-windows-arm64-v2.6.4.zip",
                    sha256 = "37023f8a3451c9234b17ee2089a03dc344ce90d803b5b359cb6c46682b0549b4",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

local function required_files()
    local win = os.getenv("OS") == "Windows_NT"
    local ext = win and ".exe" or ""
    local files = {
        "easytier-cli" .. ext,
        "easytier-core" .. ext,
        "easytier-web" .. ext,
        "easytier-web-embed" .. ext,
    }
    if win then
        files[#files + 1] = "WinDivert64.sys"
        files[#files + 1] = "wintun.dll"
        files[#files + 1] = "Packet.dll"
    end
    return files
end
function installed()
    return payload.present(required_files())
end
function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local filename = archive:match("([^/]+)$") or ""
    local stem = filename:gsub("%.zip$", "")
    local root = stem:gsub("%-v" .. pkginfo.version() .. "$", "")
    payload.unpack{ extracted = { root, stem }, strip = 1 }
    local dir = pkginfo.install_dir()
    local files = required_files()
    payload.require(files)
    if os.getenv("OS") ~= "Windows_NT" then
        for _, file in ipairs(files) do
            shell.exec({"chmod", "+x", dir .. "/" .. file})
        end
    end
    return payload.require(files)
end
function config()
    local bindir = pkginfo.install_dir()
    xvm.add(package.name, { type = "group" })
    local binding = package.name .. "@" .. pkginfo.version()
    xvm.add("easytier-cli", { bindir = bindir, binding = binding })
    xvm.add("easytier-core", { bindir = bindir, binding = binding })
    return true
end
function uninstall()
    xvm.remove("easytier-core")
    xvm.remove("easytier-cli")
    xvm.remove(package.name)
    return true
end


