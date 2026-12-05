-- Upstream also ships macOS binaries, but xim:git has no macOS resource.
-- Keep repository analysis dependency-complete rather than using the host Git.
package = {
    spec = "2",
    name = "git-sizer",
    description = "Compute size metrics for Git repositories and identify scaling problems",
    homepage = "https://github.com/github/git-sizer",
    repo = "https://github.com/github/git-sizer",
    docs = "https://github.com/github/git-sizer#usage",
    maintainers = {"GitHub"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64"},
    status = "stable",
    categories = {"git", "tools"},
    keywords = {"git", "repository", "size", "analysis"},
    programs = {"git-sizer"},
    xvm_enable = true,
    xpm = {
        source = "https://github.com/github/git-sizer/releases/download/v${version}/git-sizer-${version}-${os}-${arch_alias}.zip",
        linux = {
            deps = { runtime = {"xim:git"} },
            ["latest"] = { ref = "1.6.0" },
            ["1.6.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "392d01906c0e787c2bdc9e6e8b172a7e2004cb36c0ae592f15f00fc81bc88862",
                },
            },
        },
        windows = {
            deps = { runtime = {"xim:git"} },
            ["latest"] = { ref = "1.6.0" },
            ["1.6.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "f730701270ef9a16cc9f3bd27074f80e517d10e88f50493f643abad8415352c0",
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

local DOCUMENTS = {"LICENSE.md", "LICENSE-spf13-pflag", "README.md"}

local function required_files(exe)
    local files = {exe}
    for _, name in ipairs(DOCUMENTS) do files[#files + 1] = name end
    return files
end

function installed()
    assert(type(payload.present) == "function", "git-sizer requires the index payload module")
    return payload.present(required_files("git-sizer"))
        or payload.present(required_files("git-sizer.exe"))
end

function install()
    assert(type(payload.require) == "function", "git-sizer requires the index payload module")
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local parent = archive:match("^(.*)/[^/]+$") or "."
    local windows = archive:find("-windows-", 1, true) ~= nil
    local exe = windows and "git-sizer.exe" or "git-sizer"
    local files = required_files(exe)
    local dir = pkginfo.install_dir()
    if os.isfile(parent .. "/" .. exe) then
        os.tryrm(dir)
        fs.mkdir_p(dir)
        for _, name in ipairs(files) do
            os.mv(parent .. "/" .. name, dir .. "/" .. name)
        end
    else
        -- Windows leaves the flat zip intact; the helper selects System32 tar.
        payload.unpack{}
    end
    if not windows then
        system.exec(string.format('chmod +x "%s"', dir .. "/" .. exe))
    end
    return payload.require(files)
end

function config()
    xvm.add("git-sizer", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("git-sizer")
    return true
end
