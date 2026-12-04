package = {
    spec = "2",
    name = "taskwarrior-tui",
    description = "A terminal user interface for a separately installed Taskwarrior 3.x backend",
    homepage = "https://kdheepak.com/taskwarrior-tui/",
    repo = "https://github.com/kdheepak/taskwarrior-tui",
    docs = "https://kdheepak.com/taskwarrior-tui/installation/",
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64"},
    status = "stable",
    categories = {"tools", "cli"},
    keywords = {"taskwarrior", "tui", "tasks", "productivity"},
    programs = {"taskwarrior-tui"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/kdheepak/taskwarrior-tui/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/kdheepak/taskwarrior-tui/releases/download/${tag}/taskwarrior-tui-x86_64-unknown-linux-musl.tar.gz",
                    },
                } },
            },
        },
    },

    -- Taskwarrior's `task` backend is not in this index. The existing `task`
    -- package is go-task, an unrelated build runner; do not depend on it.
    -- This package installs only the TUI, not Taskwarrior or its configuration.
    xpm = {
        linux = {
            -- Upstream's musl executable is static PIE (no interpreter/NEEDED).
            source = "https://github.com/kdheepak/taskwarrior-tui/releases/download/v${version}/taskwarrior-tui-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "0.27.0" },
            ["0.27.0"] = {
                sha256 = {
                    x86_64 = "b10a64a977b9b289d79cc292af8b05bc9e8e2efd2b6dd64f0f449337c9c3d530",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")

function installed()
    return os.isfile(pkginfo.install_dir() .. "/taskwarrior-tui")
end

function install()
    -- The verified upstream archive contains just this executable at its root.
    os.mkdir(pkginfo.install_dir())
    os.mv("taskwarrior-tui", pkginfo.install_dir() .. "/taskwarrior-tui")
    return installed()
end

function config()
    xvm.add("taskwarrior-tui")
    return true
end

function uninstall()
    xvm.remove("taskwarrior-tui")
    return true
end