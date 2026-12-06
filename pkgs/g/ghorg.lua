-- Upstream also ships macOS and Windows ARM64 binaries. Those targets are not
-- exposed until the index has a matching xim:git runtime provider.
package = {
    spec = "2",
    name = "ghorg",
    description = "Clone and manage all repositories from an organization or user",
    homepage = "https://github.com/gabrie30/ghorg",
    repo = "https://github.com/gabrie30/ghorg",
    docs = "https://github.com/gabrie30/ghorg#readme",
    authors = {"gabrie30"},
    maintainers = {"gabrie30"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"git", "tools"},
    keywords = {"ghorg", "git", "github", "gitlab", "clone", "backup"},
    programs = {"ghorg"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/gabrie30/ghorg/releases",
            resources = { GLOBAL = { url = {
                linux = {
                    x86_64 = "https://github.com/gabrie30/ghorg/releases/download/${tag}/ghorg_${version}_Linux_x86_64.tar.gz",
                    aarch64 = "https://github.com/gabrie30/ghorg/releases/download/${tag}/ghorg_${version}_Linux_arm64.tar.gz",
                },
                windows = {
                    x86_64 = "https://github.com/gabrie30/ghorg/releases/download/${tag}/ghorg_${version}_Windows_x86_64.tar.gz",
                },
            } } },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/gabrie30/ghorg/releases/download/v${version}/ghorg_${version}_Linux_${arch_alias}.tar.gz",
            deps = { runtime = {"xim:git"} },
            latest = { ref = "1.11.18" },
            ["1.11.18"] = {
                arch_alias = {x86_64 = "x86_64", aarch64 = "arm64"},
                sha256 = {
                    x86_64 = "1fd5ff435f551485b1cf2ab8776d0468e5ef90170e1b56a287e12e28b2a23405",
                    aarch64 = "0b4172863153be0377a4ca75b7839a2cb62f52f499e123e6a9d829145815c27d",
                },
            },
        },
        windows = {
            source = "https://github.com/gabrie30/ghorg/releases/download/v${version}/ghorg_${version}_Windows_${arch_alias}.tar.gz",
            deps = { runtime = {"xim:git"} },
            latest = { ref = "1.11.18" },
            ["1.11.18"] = {
                arch_alias = {x86_64 = "x86_64"},
                sha256 = {
                    x86_64 = "1f6317cce4a7377a8799fb60ef8867714263770b46c6496ea3407f39afa6180c",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")
import("xim.pkgindex.winpath")

local function is_windows()
    return os.getenv("OS") == "Windows_NT"
        or pkginfo.install_dir():match("^[A-Za-z]:") ~= nil
end

local function required_files()
    return {is_windows() and "ghorg.exe" or "ghorg", "LICENSE", "README.md", "CHANGELOG.md"}
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if not os.isfile(archive) then error("ghorg: archive missing at " .. archive) end
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    -- The upstream tarballs are flat; never move the shared extraction cache.
    if is_windows() then
        local root = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
        -- exec-quoting-ok: System32 tar avoids MSYS drive-letter parsing.
        system.exec(root .. "\\System32\\tar.exe -xzf " .. shell.quote(winpath.native(archive))
            .. " -C " .. shell.quote(winpath.native(dir)))
    else
        shell.exec({"tar", "-xzf", archive, "-C", dir})
        shell.exec({"chmod", "+x", dir .. "/ghorg"})
    end
    return payload.require(required_files())
end

function config()
    xvm.add("ghorg", {bindir = pkginfo.install_dir()})
    return true
end

function uninstall()
    xvm.remove("ghorg")
    return true
end
