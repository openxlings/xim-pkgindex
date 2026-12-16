-- Official V1.75.0 Go helper binaries (analyze-go, status-go) for Mole (xim:mole).
-- Upstream's binaries-darwin-*.tar.gz release assets carry ONLY these two helpers;
-- the shell application itself lives in xim:mole, which depends on this package.
package = {
    spec = "2",
    name = "mole-helpers",
    description = "Prebuilt Go helper binaries (analyze-go, status-go) for Mole (xim:mole)",
    type = "package",
    licenses = { "GPL-3.0" },
    authors = { "tw93" },
    repo = "https://github.com/tw93/Mole",
    homepage = "https://mole.fit",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "system" },
    keywords = { "mole", "helpers", "macos", "disk", "analyzer", "status" },
    -- Nothing callable: xim:mole copies analyze-go and status-go into its own
    -- bin/ at install time; a shim would name a command that does not exist.
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/tw93/Mole/releases",
            tag = "V${version}",
            resources = {
                GLOBAL = { url = {
                    macosx = {
                        x86_64 = "https://github.com/tw93/Mole/releases/download/${tag}/binaries-darwin-amd64.tar.gz",
                        aarch64 = "https://github.com/tw93/Mole/releases/download/${tag}/binaries-darwin-arm64.tar.gz",
                    },
                } },
            },
        },
    },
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

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

local HELPERS = { "bin/analyze-go", "bin/status-go" }

function installed()
    return payload.present(HELPERS)
end

function install()
    local dir = pkginfo.install_dir()
    local bindir = dir .. "/bin"
    local archive = tostring(pkginfo.install_file())
    -- Extract this archive into bin/ rather than picking up files left in runtimedir.
    os.tryrm(dir)
    fs.mkdir_p(bindir)
    shell.exec({ "/usr/bin/tar", "-xzf", archive, "-C", bindir })
    -- The framework selected the architecture; consume that archive's names
    -- rather than repeating host/architecture detection inside the recipe.
    for _, helper in ipairs({ "analyze", "status" }) do
        local binary
        for _, arch in ipairs({ "amd64", "arm64" }) do
            local candidate = bindir .. "/" .. helper .. "-darwin-" .. arch
            if os.isfile(candidate) then binary = candidate; break end
        end
        if not binary then error("mole-helpers: missing official " .. helper .. " helper") end
        os.mv(binary, bindir .. "/" .. helper .. "-go")
    end
    shell.exec({ "/bin/chmod", "+x", bindir .. "/analyze-go", bindir .. "/status-go" })
    return payload.require(HELPERS)
end

function config()
    -- A group node: nothing of this package is callable, and a default
    -- program node would mint a shim that always fails (xlings#452).
    -- Consumers reach the payload through pkginfo.dep_install_dir.
    xvm.add(package.name, { type = "group" })
    return true
end

function uninstall()
    xvm.remove(package.name)
    return true
end
