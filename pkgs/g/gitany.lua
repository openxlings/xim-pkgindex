-- Written by `mcpp emit xpkg --package` from gitany's universal package
-- (gitany-<version>-openkal.tar.gz, `mcpp pack --profile release --target openkal
-- --mode vendored` of the program's ok images over openkal-platform), with the
-- index's own parts added: description, authors, license, repo, the CN mirror.
--
-- One asset serves every system: the package holds the x86_64 and aarch64
-- images and the launchers bin/gitany and bin/gitany.exe, so one table serves
-- every platform. It does not carry its loader: the package depends on
-- xim:okrun, which xlings installs once and every such package reuses
-- (docs/14-openkal-programs.md); which systems the loader serves is the
-- loader's to declare (pkgs/o/okrun.lua).
-- GLOBAL is the upstream release; CN is the same bytes at
-- gitcode.com/xlings-res-1/gitany (one `gitany mirror --plan`: the release
-- ensured, the four assets uploaded, then `mirror --verify` read back), so
-- one sha256 serves both. The second organisation:
-- xlings-res holds its limit of 500 projects.
-- Maintained by hand: the upstream declares no automatic update.
--
-- Tab completion is stated as intent here (`register_completion{ name, bin,
-- args }`, `unregister_completion(name)`); generating the script from the
-- just-installed binary, checking it, placing it and maintaining the marked
-- block in xlings' own profiles (never the user's ~/.bashrc, config.fish or
-- PowerShell profile) is xim.pkgindex.shell_profile's business, for every
-- package alike. `gitany completion <shell>` prints the script.

-- The client looks up the section of its own platform, so the three sections
-- stay; they are one table (docs/specs/xpackage-v2.md, "Platforms that share
-- their versions").
local versions = {
    deps = { "xim:okrun" },
    ["latest"] = { ref = "2026.12.5.1" },
    ["2026.12.5.1"] = {
        url = {
            GLOBAL = "https://github.com/Sunrisepeak/gitany/releases/download/v2026.12.5.1/gitany-2026.12.5.1-openkal.tar.gz",
            CN = "https://gitcode.com/xlings-res-1/gitany/releases/download/v2026.12.5.1/gitany-2026.12.5.1-openkal.tar.gz",
        },
        sha256 = {
            ["aarch64"] = "6892525e476a6b061a21f1cb348823d1676e01b5bf5384792d1c5872b06378a7",
            ["x86_64"] = "6892525e476a6b061a21f1cb348823d1676e01b5bf5384792d1c5872b06378a7",
        },
    },
    ["2026.12.4.1"] = {
        url = {
            GLOBAL = "https://github.com/Sunrisepeak/gitany/releases/download/v2026.12.4.1/gitany-2026.12.4.1-openkal.tar.gz",
            CN = "https://gitcode.com/xlings-res-1/gitany/releases/download/v2026.12.4.1/gitany-2026.12.4.1-openkal.tar.gz",
        },
        sha256 = {
            ["aarch64"] = "adb41770f9930f37cbb1cae484d6b02108b7191aeb21c8d392c393f763ab2ff4",
            ["x86_64"] = "adb41770f9930f37cbb1cae484d6b02108b7191aeb21c8d392c393f763ab2ff4",
        },
    },
    ["2026.12.3.5"] = {
        url = {
            GLOBAL = "https://github.com/Sunrisepeak/gitany/releases/download/v2026.12.3.5/gitany-2026.12.3.5-openkal.tar.gz",
            CN = "https://gitcode.com/xlings-res-1/gitany/releases/download/v2026.12.3.5/gitany-2026.12.3.5-openkal.tar.gz",
        },
        sha256 = {
            ["aarch64"] = "55b62a33a2dbf5c9cc858dc5c9aa5bc6b2be72923437ab33b91e68c8d6bde2d6",
            ["x86_64"] = "55b62a33a2dbf5c9cc858dc5c9aa5bc6b2be72923437ab33b91e68c8d6bde2d6",
        },
        revision = 1,
    },
    ["2026.12.3.4"] = {
        url = "https://github.com/Sunrisepeak/gitany/releases/download/v2026.12.3.4/gitany-2026.12.3.4-openkal.tar.gz",
        sha256 = {
            ["aarch64"] = "6e129adbd668e693e9145a28b02a470194baa121ccf8c1399bc74944406c13dc",
            ["x86_64"] = "6e129adbd668e693e9145a28b02a470194baa121ccf8c1399bc74944406c13dc",
        },
    },
    ["2026.12.3.3"] = {
        url = {
            GLOBAL = "https://github.com/Sunrisepeak/gitany/releases/download/v2026.12.3.3/gitany-2026.12.3.3-openkal.tar.gz",
            CN = "https://gitcode.com/xlings-res-1/gitany/releases/download/v2026.12.3.3/gitany-2026.12.3.3-openkal.tar.gz",
        },
        sha256 = {
            ["aarch64"] = "dbd8de8a103472c144587a8c2697aebad2d4b11f61762e0a45279058b90c8962",
            ["x86_64"] = "dbd8de8a103472c144587a8c2697aebad2d4b11f61762e0a45279058b90c8962",
        },
    },
    ["2026.12.3.2"] = {
        url = {
            GLOBAL = "https://github.com/Sunrisepeak/gitany/releases/download/v2026.12.3.2/gitany-2026.12.3.2-openkal.tar.gz",
            CN = "https://gitcode.com/xlings-res-1/gitany/releases/download/v2026.12.3.2/gitany-2026.12.3.2-openkal.tar.gz",
        },
        sha256 = {
            ["aarch64"] = "781d6ddb564c449ee90a275eda179463549803c13b24751b29cff08732f4e783",
            ["x86_64"] = "781d6ddb564c449ee90a275eda179463549803c13b24751b29cff08732f4e783",
        },
    },
    ["2026.12.3.1"] = {
        url = {
            GLOBAL = "https://github.com/Sunrisepeak/gitany/releases/download/v2026.12.3.1/gitany-2026.12.3.1-openkal.tar.gz",
            CN = "https://gitcode.com/xlings-res-1/gitany/releases/download/v2026.12.3.1/gitany-2026.12.3.1-openkal.tar.gz",
        },
        sha256 = {
            ["aarch64"] = "3291b1040e8947e2dde8dcc52670f94858758205951498d530b927625bf111a5",
            ["x86_64"] = "3291b1040e8947e2dde8dcc52670f94858758205951498d530b927625bf111a5",
        },
    },
}

package = {
    spec = "2",
    name = "gitany",
    description = "One static CLI for releases, issues, pull requests and CI runs on any git platform (GitHub, GitLab, Gitee, GitCode, and your own) — one ok-image package for every system",

    authors = {"Sunrisepeak"},
    maintainers = {"https://github.com/Sunrisepeak/gitany/graphs/contributors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/Sunrisepeak/gitany",
    docs = "https://github.com/Sunrisepeak/gitany#readme",
    homepage = "https://github.com/Sunrisepeak/gitany",
    type = "package",
    status = "dev", -- the first release; the command surface still moves
    categories = {"cli", "tools", "devops", "git"},
    keywords = {"git", "release", "issue", "pull request", "ci", "github", "gitlab", "gitee", "gitcode", "openkal"},
    archs = {"aarch64", "x86_64"},
    programs = {"gitany"},
    xvm_enable = true,
    xpm = {
        linux = versions,
        macosx = versions,
        windows = versions,
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.log")

local function gitany_bin()
    local exe = "gitany"
    if os.host() == "windows" then
        exe = "gitany.exe"
    end
    return path.join(pkginfo.install_dir(), "bin", exe)
end

-- The module is imported INSIDE the hooks: uninstall() runs from a snapshot of
-- this file where a top-level import of an index lib is a silent no-op stub
-- (openxlings/xlings#743). Best-effort by its contract: an older xlings costs
-- the completion, never the install.
local function profile_lib()
    local lib = import("xim.pkgindex.shell_profile")
    if type(lib.register_completion) ~= "function" then
        log.warn("gitany: xim.pkgindex.shell_profile is not available here, tab completion left as it is")
        return nil
    end
    return lib
end

function install()
    -- The archive's one top-level directory is the package; it is named
    -- after the archive, which xim unpacks beside it.
    local top = pkginfo.install_file()
    for _, ext in ipairs({ ".tar.gz" }) do
        if top:sub(-#ext) == ext then top = top:sub(1, #top - #ext) break end
    end
    if not os.isdir(top) then return false end
    os.tryrm(pkginfo.install_dir())
    os.mv(top, pkginfo.install_dir())
    return os.isdir(pkginfo.install_dir())
end

function config()
    local opts = { bindir = path.join(pkginfo.install_dir(), "bin") }
    if os.host() == "windows" then opts.alias = "gitany.exe" end
    xvm.add("gitany", opts)
    local lib = profile_lib()
    if lib then
        lib.register_completion{ name = "gitany", bin = gitany_bin(),
                                 args = { "completion", "{shell}" } }
    end
    return true
end

function uninstall()
    xvm.remove("gitany")
    local lib = profile_lib()
    if lib then
        lib.unregister_completion("gitany")
    end
    return true
end
