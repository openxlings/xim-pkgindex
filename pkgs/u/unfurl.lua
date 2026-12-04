-- Official upstream archives for v0.4.3; each hash was recomputed from the
-- corresponding release asset. Upstream publishes only amd64 for these OSes.
-- The archive contains only the CLI binary; installation has no system effects.
package = {
    spec = "2",
    name = "unfurl",
    description = "Extract fields from URLs provided on stdin",
    homepage = "https://github.com/tomnomnom/unfurl",
    authors = {"Tom Hudson"},
    licenses = {"MIT"},
    repo = "https://github.com/tomnomnom/unfurl",
    type = "package",
    archs = {"x86_64"},
    status = "stable",
    categories = {"network", "cli", "tools"},
    keywords = {"unfurl", "url", "domain", "query"},
    programs = {"unfurl"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/tomnomnom/unfurl/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/tomnomnom/unfurl/releases/download/${tag}/unfurl-linux-amd64-${version}.tgz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/tomnomnom/unfurl/releases/download/${tag}/unfurl-darwin-amd64-${version}.tgz",
                        },
                        windows = {
                            x86_64 = "https://github.com/tomnomnom/unfurl/releases/download/${tag}/unfurl-windows-amd64-${version}.zip",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/tomnomnom/unfurl/releases/download/v${version}/unfurl-linux-${arch_alias}-${version}.tgz",
            ["latest"] = { ref = "0.4.3" },
            ["0.4.3"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "a5d0aed73af8fc0fcbd999422addd0f644e62457bad89d508e295cd2accd71d6",
                },
            },
        },
        macosx = {
            source = "https://github.com/tomnomnom/unfurl/releases/download/v${version}/unfurl-darwin-${arch_alias}-${version}.tgz",
            ["latest"] = { ref = "0.4.3" },
            ["0.4.3"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "473767b4edde38320732ec93f4347276ff3389260549cb7d785b6bc34b53d3ff",
                },
            },
        },
        windows = {
            source = "https://github.com/tomnomnom/unfurl/releases/download/v${version}/unfurl-windows-${arch_alias}-${version}.zip",
            ["latest"] = { ref = "0.4.3" },
            ["0.4.3"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "0307c40ae6bea5aec7aa6f676bdf4034415027d135d1b52ec4d036d426cfd032",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

function installed()
    return payload.present{"unfurl"} or payload.present{"unfurl.exe"}
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then error("unfurl: install_file is empty") end

    local dir = pkginfo.install_dir()
    local is_windows = archive:match("%.zip$") ~= nil
    local exe = is_windows and "unfurl.exe" or "unfurl"

    if is_windows then
        payload.unpack{}
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({"tar", "-xzf", archive, "-C", dir})
        shell.exec({"chmod", "+x", dir .. "/" .. exe})
    end

    payload.require{exe}
    return true
end

function config()
    xvm.add("unfurl", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("unfurl")
    return true
end
