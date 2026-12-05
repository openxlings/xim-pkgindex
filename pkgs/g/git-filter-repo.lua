-- The official release is architecture-independent Python, not a compiled binary.
-- macOS awaits an indexed xim:git provider. Windows is intentionally not claimed:
-- this POSIX Python invocation has not been verified with Windows xvm dispatch.
package = {
    spec = "2",
    name = "git-filter-repo",
    description = "Fast, flexible Git repository history rewriting",
    homepage = "https://github.com/newren/git-filter-repo",
    repo = "https://github.com/newren/git-filter-repo",
    docs = "https://github.com/newren/git-filter-repo/blob/main/Documentation/git-filter-repo.txt",
    authors = {"Elijah Newren"},
    licenses = {"MIT", "GPL-2.0-only"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"git", "tools"},
    keywords = {"git", "history", "rewrite", "filter-repo"},
    programs = {"git-filter-repo"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/newren/git-filter-repo/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/newren/git-filter-repo/releases/download/${tag}/git-filter-repo-${version}.tar.xz",
                        aarch64 = "https://github.com/newren/git-filter-repo/releases/download/${tag}/git-filter-repo-${version}.tar.xz",
                    },
                } },
            },
        },
    },
    xpm = {
        source = {
            GLOBAL = "https://github.com/newren/git-filter-repo/releases/download/v${version}/git-filter-repo-${version}.tar.xz",
        },
        linux = {
            deps = { runtime = {"xim:git@>=2.22", "xim:python@>=3.6"} },
            ["latest"] = { ref = "2.47.0" },
            ["2.47.0"] = {
                -- Both architectures consume these same official release bytes.
                sha256 = {
                    x86_64 = "4662cbe5918196a9f1b5b3e1211a32e61cff1812419c21df4f47c5439f09e902",
                    aarch64 = "4662cbe5918196a9f1b5b3e1211a32e61cff1812419c21df4f47c5439f09e902",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

local required_files = {
    "git-filter-repo", "COPYING", "COPYING.mit", "COPYING.gpl",
    "Documentation/man1/git-filter-repo.1",
}

function installed()
    return payload.present(required_files)
end

function install()
    payload.unpack{ extracted = "git-filter-repo-" .. pkginfo.version() }
    return payload.require(required_files)
end

function config()
    local python = pkginfo.dep_install_dir("xim:python")
    if not python or not os.isfile(python .. "/bin/python3") then
        error("git-filter-repo: the declared Python dependency has no bin/python3")
    end
    payload.require(required_files)
    -- xvm resolves python3 inside this dependency's bindir, not a host shebang.
    -- Git finds the git-filter-repo shim on the active SubOS PATH. Arguments
    -- remain quoted, including installations and repository paths with spaces.
    xvm.add("git-filter-repo", {
        bindir = python .. "/bin",
        alias = "python3 " .. shell.quote(pkginfo.install_dir() .. "/git-filter-repo"),
    })
    return true
end

function uninstall()
    xvm.remove("git-filter-repo")
    return true
end
