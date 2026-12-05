-- Upstream also ships macOS and Windows ARM64, but xim:git does not yet
-- provide those targets. Keep this matrix installable without host Git.
package = {
    spec = "2",
    name = "git-town",
    description = "High-level Git workflow automation for stacked branches",
    homepage = "https://www.git-town.com",
    repo = "https://github.com/git-town/git-town",
    docs = "https://www.git-town.com/commands",
    maintainers = {"git-town"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"git", "tools"},
    keywords = {"git", "branches", "stacked", "workflow"},
    programs = {"git-town"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/git-town/git-town/releases",
            resources = { GLOBAL = { url = {
                linux = {
                    x86_64 = "https://github.com/git-town/git-town/releases/download/${tag}/git-town_linux_intel_64.tar.gz",
                    aarch64 = "https://github.com/git-town/git-town/releases/download/${tag}/git-town_linux_arm_64.tar.gz",
                },
                windows = {
                    x86_64 = "https://github.com/git-town/git-town/releases/download/${tag}/git-town_windows_intel_64.zip",
                },
            } } },
        },
    },
    xpm = {
        linux = {
            deps = { runtime = {"xim:git"} },
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/git-town
                GLOBAL = "https://github.com/git-town/git-town/releases/download/v${version}/git-town_linux_${arch_alias}_64.tar.gz",
                CN = "https://gitcode.com/xlings-res/git-town/releases/download/${version}/git-town_linux_${arch_alias}_64.tar.gz",
            },
            ["latest"] = { ref = "24.2.0" },
            ["24.2.0"] = {
                arch_alias = { x86_64 = "intel", aarch64 = "arm" },
                sha256 = {
                    x86_64 = "32ed5e9a7d96784c1aede35bc233c2fcd548e36042688a938278f7b5aa49851c",
                    aarch64 = "635633fb9bdc7d761803de39a27f3c7ae99597b4e40618dec4f3b1c9b81ac423",
                },
                revision = 1,
            },
        },
        windows = {
            deps = { runtime = {"xim:git"} },
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/git-town
                GLOBAL = "https://github.com/git-town/git-town/releases/download/v${version}/git-town_windows_${arch_alias}_64.zip",
                CN = "https://gitcode.com/xlings-res/git-town/releases/download/${version}/git-town_windows_${arch_alias}_64.zip",
            },
            ["latest"] = { ref = "24.2.0" },
            ["24.2.0"] = {
                arch_alias = { x86_64 = "intel" },
                sha256 = {
                    x86_64 = "583ea41342fb109a9d4a860b74f0a48e40e1dff5feb1ada722b6453a48338bd9",
                },
                revision = 1,
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files(exe)
    return { exe, "LICENSE", "README.md", "CHANGELOG.md" }
end

function installed()
    return payload.present(required_files("git-town"))
        or payload.present(required_files("git-town.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    local is_win = archive:match("%.zip$") ~= nil
    if is_win then
        payload.unpack{}
    else
        if not os.isfile(archive) then
            error("git-town: archive not found: " .. archive)
        end
        local dir = pkginfo.install_dir()
        os.tryrm(dir)
        fs.mkdir_p(dir)
        system.exec(string.format([[tar -xzf "%s" -C "%s"]], archive, dir))
        system.exec(string.format([[chmod +x "%s/git-town"]], dir))
    end
    payload.require(required_files(is_win and "git-town.exe" or "git-town"))
    return true
end

function config()
    xvm.add("git-town", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("git-town")
    return true
end
