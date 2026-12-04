package = {
    spec = "2",
    name = "up",
    description = "Ultimate Plumber: interactively build shell pipelines with live output previews",
    type = "package",
    archs = { "x86_64" },
    status = "stable",
    categories = { "tools" },
    keywords = { "shell", "pipeline", "terminal", "tui" },
    programs = { "up" },
    xvm_enable = true,
    ci = { mirror = true },
    homepage = "https://github.com/akavel/up",
    repo = "https://github.com/akavel/up",
    licenses = { "Apache-2.0" },
    extensions = {
        autoupdate = {
            source = "https://github.com/akavel/up/releases",
            resources = {
                GLOBAL = { url = {
                    linux = { x86_64 = "https://github.com/akavel/up/releases/download/${tag}/up" },
                    macosx = { x86_64 = "https://github.com/akavel/up/releases/download/${tag}/up-darwin" },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/akavel/up/releases/download/v${version}/up",
            ["latest"] = { ref = "0.4" },
            ["0.4"] = {
                sha256 = {
                    x86_64 = "7ad3008da8047ef3df6f1fe0c02f5a56ac438ec632aae57cdbbe7494851d5be6",
                },
            },
        },
        macosx = {
            source = "https://github.com/akavel/up/releases/download/v${version}/up-darwin",
            ["latest"] = { ref = "0.4" },
            ["0.4"] = {
                sha256 = {
                    x86_64 = "ac5141da94a815e6bb1543faee3170e853bec4595e96bf9640e1fcc2a9fd0a20",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")

-- Up runs $SHELL, falling back to bash then sh; it does not require bash.
-- Both official v0.4 assets are standalone x86_64 binaries, not archives.
function installed()
    return os.isfile(pkginfo.install_dir() .. "/up")
end

function install()
    local target = pkginfo.install_dir() .. "/up"
    os.mkdir(pkginfo.install_dir())
    os.mv(pkginfo.install_file(), target)
    system.exec(string.format('chmod +x "%s"', target))
    if not os.isfile(target) then
        error("up: executable missing after install at " .. target)
    end
    return true
end

function config()
    xvm.add("up", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("up")
    return true
end
