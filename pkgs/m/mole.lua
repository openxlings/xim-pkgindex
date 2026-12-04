-- The release tarballs contain ONLY Go helpers. Install the complete tagged
-- shell application as well, retaining every command and library module.
-- Manual updates: the source archive and both helper archives must be reviewed
-- together; a helper-only autoupdate cannot update the application's source pin.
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
        source = "https://github.com/tw93/Mole/releases/download/V${version}/binaries-darwin-${arch_alias}.tar.gz",
        macosx = {
            ["latest"] = { ref = "1.75.0" },
            ["1.75.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "536dc6d9652242e2f8b49a968506cf6889e662d7202c33455d9cbfd4ddc6d49e",
                    aarch64 = "d1f1dc554a6e525cecf1eb0f7d41be7559a4b827b7bd698eb4dc758c9d356b39",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

-- Official V1.75.0 tag, commit 9c8d45cfa256df5fdce8c804e28b6b486bd6efaf.
local SOURCE_URL = "https://codeload.github.com/tw93/Mole/tar.gz/refs/tags/V1.75.0"
local SOURCE_SHA256 = "120a3ebaf9102a64c1ae12ee1fd3bac34db2b6380ac58993dafb2c18c5862594"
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

local function quote(value)
    return "'" .. value:gsub("'", "'\\''") .. "'"
end

function installed()
    return payload.present(FILES)
end

function install()
    local dir = pkginfo.install_dir()
    local source = dir .. "/.mole-source.tar.gz"
    os.mkdir(dir)
    -- Use stock macOS tools; never invoke upstream's installer (sudo/config).
    system.exec("/usr/bin/curl -fLsS --connect-timeout 15 --max-time 120 -o "
        .. quote(source) .. " " .. quote(SOURCE_URL))
    local digest = os.iorun("/usr/bin/shasum -a 256 " .. quote(source))
    if digest:match("^(%x+)") ~= SOURCE_SHA256 then
        error("mole: source archive SHA256 mismatch")
    end
    system.exec("/usr/bin/tar -xzf " .. quote(source)
        .. " --strip-components=1 -C " .. quote(dir))
    os.tryrm(source)
    system.exec("/usr/bin/tar -xzf " .. quote(pkginfo.install_file())
        .. " -C " .. quote(dir .. "/bin"))
    -- The framework selected the architecture; consume that archive's names
    -- rather than repeating host/architecture detection inside the recipe.
    for _, helper in ipairs({ "analyze", "status" }) do
        local binary
        for _, arch in ipairs({ "amd64", "arm64" }) do
            local candidate = dir .. "/bin/" .. helper .. "-darwin-" .. arch
            if os.isfile(candidate) then binary = candidate; break end
        end
        if not binary then error("mole: missing official " .. helper .. " helper") end
        os.mv(binary, dir .. "/bin/" .. helper .. "-go")
    end
    system.exec("/bin/chmod +x " .. quote(dir .. "/mole") .. " " .. quote(dir .. "/mo")
        .. " " .. quote(dir .. "/bin") .. "/*")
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
