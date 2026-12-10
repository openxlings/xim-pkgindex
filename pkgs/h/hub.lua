-- macOS is intentionally omitted: xim:git has no macOS resource, so hub
-- could not run there without borrowing an unmanaged host Git.
package = {
    spec = "2",
    name = "hub",
    description = "A command-line tool that makes Git easier to use with GitHub",
    homepage = "https://hub.github.com",
    repo = "https://github.com/mislav/hub",
    docs = "https://hub.github.com/hub.1.html",
    maintainers = {"mislav"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"git", "tools"},
    keywords = {"git", "github", "cli"},
    programs = {"hub"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/mislav/hub/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/mislav/hub/releases/download/${tag}/hub-linux-amd64-${version}.tgz",
                        aarch64 = "https://github.com/mislav/hub/releases/download/${tag}/hub-linux-arm64-${version}.tgz",
                    },
                    windows = {
                        x86_64 = "https://github.com/mislav/hub/releases/download/${tag}/hub-windows-amd64-${version}.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/mislav/hub/releases/download/v${version}/hub-linux-${arch_alias}-${version}.tgz",
            deps = { runtime = {"xim:git"} },
            ["latest"] = { ref = "2.14.2" },
            ["2.14.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "74d95fdfb3c78c8af4e2025b04b916ad905ab99a361778500d58269847c7922d",
                    aarch64 = "53670fe3ed3d590dc1194257497c7b27b35daf2bfb5b497b1a49e50b3f5a0e61",
                },
            },
        },
        windows = {
            source = "https://github.com/mislav/hub/releases/download/v${version}/hub-windows-${arch_alias}-${version}.zip",
            deps = { runtime = {"xim:git"} },
            ["latest"] = { ref = "2.14.2" },
            ["2.14.2"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "2ad771ff5e5e47c8d48aa22f6852ebef87e1fe0f53a1194ddcbe615a9ddbc59e",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files(windows)
    if windows then
        return {"bin/hub.exe", "LICENSE.txt", "README.txt", "share/doc/hub-doc/hub.1.html"}
    end
    return {"bin/hub", "LICENSE", "README.md", "share/man/man1/hub.1"}
end

function installed()
    assert(type(payload.present) == "function", "hub requires the index payload module")
    return payload.present(required_files(false)) or payload.present(required_files(true))
end

function install()
    assert(type(payload.require) == "function", "hub requires the index payload module")
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local name = archive:match("([^/]+)$")
    local windows = name:match("%.zip$") ~= nil
    payload.unpack{ extracted = name:gsub("%.tgz$", ""):gsub("%.zip$", "") }
    return payload.require(required_files(windows))
end

function config()
    xvm.add("hub", { bindir = pkginfo.install_dir() .. "/bin" })
    return true
end

function uninstall()
    xvm.remove("hub")
    return true
end
