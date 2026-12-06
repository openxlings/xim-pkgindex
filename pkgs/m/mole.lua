-- Official tagged shell application tree for tw93/Mole (V1.75.0, commit 9c8d45cfa256df5fdce8c804e28b6b486bd6efaf).
-- The per-architecture Go helpers live in the companion xim:mole-helpers package
-- and are copied beside bin/analyze.sh and bin/status.sh at install time.
-- Manual updates: FILES enumerates the tagged bin/ and lib/ runtime modules so
-- installed() rejects an incomplete tree; review tag layout changes on bump.
package = {
    spec = "2",
    name = "mole",
    description = "Mac maintenance CLI with disk analysis, cleanup and system status",
    type = "package",
    licenses = { "GPL-3.0" },
    authors = { "tw93" },
    repo = "https://github.com/tw93/Mole",
    homepage = "https://mole.fit",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "system" },
    keywords = { "macos", "disk", "cleanup", "analyzer" },
    programs = { "mole", "mo" },
    xvm_enable = true,
    ci = { mirror = true },
    xpm = {
        source = "https://github.com/tw93/Mole/archive/refs/tags/V${version}.tar.gz",
        macosx = {
            deps = { runtime = { "xim:mole-helpers@1" } },
            ["latest"] = { ref = "1.75.0" },
            ["1.75.0"] = {
                -- Tag archive V1.75.0 has identical bytes on both architectures.
                sha256 = {
                    x86_64 = "120a3ebaf9102a64c1ae12ee1fd3bac34db2b6380ac58993dafb2c18c5862594",
                    aarch64 = "120a3ebaf9102a64c1ae12ee1fd3bac34db2b6380ac58993dafb2c18c5862594",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

local FILES = {
    "mole", "mo", "LICENSE", "install.sh",
    "bin/analyze-go", "bin/status-go",
    "bin/analyze.sh", "bin/clean.sh", "bin/completion.sh", "bin/history.sh",
    "bin/installer.sh", "bin/optimize.sh", "bin/purge.sh", "bin/slim.sh",
    "bin/status.sh", "bin/touchid.sh", "bin/uninstall.sh",
    "lib/check/health_json.sh",
    "lib/clean/app_caches.sh", "lib/clean/apps.sh", "lib/clean/brew.sh",
    "lib/clean/caches.sh", "lib/clean/dev.sh", "lib/clean/hints.sh",
    "lib/clean/project.sh", "lib/clean/purge_shared.sh", "lib/clean/snapshots.sh",
    "lib/clean/system.sh", "lib/clean/user.sh",
    "lib/core/app_protection.sh", "lib/core/app_protection_data.sh",
    "lib/core/base.sh", "lib/core/browser_clones.sh", "lib/core/bundle_resolver.sh",
    "lib/core/commands.sh", "lib/core/common.sh", "lib/core/file_ops.sh",
    "lib/core/help.sh", "lib/core/history.sh", "lib/core/log.sh",
    "lib/core/pkg_receipts.sh", "lib/core/sudo.sh", "lib/core/timeout.sh",
    "lib/core/timeouts.sh", "lib/core/ui.sh",
    "lib/manage/purge_paths.sh", "lib/manage/remove.sh", "lib/manage/update.sh",
    "lib/manage/whitelist.sh", "lib/optimize/catalog.sh",
    "lib/optimize/diagnostics.sh", "lib/optimize/maintenance.sh",
    "lib/optimize/outcomes.sh", "lib/optimize/tasks.sh",
    "lib/ui/app_selector.sh", "lib/ui/menu_paginated.sh", "lib/ui/menu_simple.sh",
    "lib/uninstall/batch.sh", "lib/uninstall/brew.sh", "lib/uninstall/config_refs.sh",
    "lib/uninstall/review.sh", "lib/uninstall/steam.sh",
}

function installed()
    return payload.present(FILES)
end

function install()
    payload.unpack{ extracted = "Mole-" .. pkginfo.version() }
    local dir = pkginfo.install_dir()
    local helpers = assert(pkginfo.dep_install_dir("xim:mole-helpers"),
                           "mole: xim:mole-helpers payload directory is missing")
    for _, helper in ipairs({ "analyze-go", "status-go" }) do
        local src = helpers .. "/bin/" .. helper
        if not os.isfile(src) then
            error("mole: missing helper binary in xim:mole-helpers: " .. src)
        end
        os.cp(src, dir .. "/bin/" .. helper)
    end
    local chmod_argv = { "/bin/chmod", "+x", dir .. "/mole", dir .. "/mo" }
    for _, rel in ipairs(FILES) do
        if rel:match("^bin/") then
            chmod_argv[#chmod_argv + 1] = dir .. "/" .. rel
        end
    end
    shell.exec(chmod_argv)
    return payload.require(FILES)
end

function config()
    xvm.add("mole")
    xvm.add("mo")
    return true
end

function uninstall()
    xvm.remove("mo")
    xvm.remove("mole")
    return true
end
