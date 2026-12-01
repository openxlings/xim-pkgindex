package = {
    spec = "2",
    name = "gh-dash",
    description = "A rich terminal UI for GitHub",
    homepage = "https://gh-dash.dev",
    repo = "https://github.com/dlvhdr/gh-dash",
    docs = "https://gh-dash.dev/getting-started",
    maintainers = {"dlvhdr"},
    licenses = {"MIT"},
    type = "package",
    -- github-gh currently provides only x86_64; git has no macOS resource.
    archs = {"x86_64"},
    status = "stable",
    categories = {"git", "github", "cli", "tools"},
    keywords = {"github", "terminal", "tui", "pull-request", "issues"},
    programs = {"gh-dash"},
    xvm_enable = true,
    xpm = {
        linux = {
            deps = { runtime = {"xim:github-gh", "xim:git"} },
            source = "https://github.com/dlvhdr/gh-dash/releases/download/v${version}/gh-dash_v${version}_linux-${arch_alias}",
            ["latest"] = { ref = "4.26.3" },
            ["4.26.3"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "9178abe35621ebe0d03978db0601c1f1aa9e7d42437bf71a07b6f6e43a7e7b40",
                },
            },
        },
        windows = {
            deps = { runtime = {"xim:github-gh", "xim:git"} },
            source = "https://github.com/dlvhdr/gh-dash/releases/download/v${version}/gh-dash_v${version}_windows-${arch_alias}.exe",
            ["latest"] = { ref = "4.26.3" },
            ["4.26.3"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "972d49d0dddc2b47cb6d81f0e0a18638a4753776d38d130b13b1d0026f65ac3c",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")

function installed()
    local dir = pkginfo.install_dir()
    return os.isfile(dir .. "/gh-dash") or os.isfile(dir .. "/gh-dash.exe")
end

function install()
    local file = pkginfo.install_file()
    local windows = file:match("%.exe$") ~= nil
    local dir = pkginfo.install_dir()
    local executable = dir .. (windows and "/gh-dash.exe" or "/gh-dash")
    fs.mkdir_p(dir)
    os.mv(file, executable)
    if not windows then
        system.exec(string.format([[chmod +x "%s"]], executable))
    end
    if not os.isfile(executable) then
        error("gh-dash: executable missing after install at " .. executable)
    end
    return true
end

function config()
    xvm.add("gh-dash", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("gh-dash")
    return true
end
