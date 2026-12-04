-- Upstream's Linux archives are static musl builds with flat payloads.
-- macOS is omitted: the required xim:git dependency has no macOS resource.
-- Repository initialization is deliberately left to `git branchless init`.
package = {
    spec = "2",
    name = "git-branchless",
    description = "High-velocity, branchless workflows for Git",
    homepage = "https://github.com/arxanas/git-branchless",
    repo = "https://github.com/arxanas/git-branchless",
    docs = "https://github.com/arxanas/git-branchless/wiki",
    authors = {"Waleed Khan"},
    licenses = {"MIT", "Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"git", "tools"},
    keywords = {"git", "branchless", "commits", "workflow"},
    programs = {"git-branchless"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/arxanas/git-branchless/releases",
            resources = { GLOBAL = { url = {
                linux = {
                    x86_64 = "https://github.com/arxanas/git-branchless/releases/download/${tag}/git-branchless-${tag}-x86_64-unknown-linux-musl.tar.gz",
                    aarch64 = "https://github.com/arxanas/git-branchless/releases/download/${tag}/git-branchless-${tag}-aarch64-unknown-linux-musl.tar.gz",
                },
                windows = {
                    x86_64 = "https://github.com/arxanas/git-branchless/releases/download/${tag}/git-branchless-${tag}-x86_64-pc-windows-msvc.zip",
                },
            } } },
        },
    },

    xpm = {
        linux = {
            deps = { runtime = {"xim:git"} },
            source = "https://github.com/arxanas/git-branchless/releases/download/v${version}/git-branchless-v${version}-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "0.11.1" },
            ["0.11.1"] = {
                sha256 = {
                    x86_64 = "18e924fba1862ae234651b2b2de40ccf6ee2dd9b068279705a0d242f5d413e00",
                    aarch64 = "acb104bb91b69acd10ea0c8f9c1281ecce07c1346bee762317147d0fdf8e7463",
                },
            },
        },
        windows = {
            deps = { runtime = {"xim:git", "xim:vcruntime"} },
            source = "https://github.com/arxanas/git-branchless/releases/download/v${version}/git-branchless-v${version}-${arch}-pc-windows-msvc.zip",
            ["latest"] = { ref = "0.11.1" },
            ["0.11.1"] = {
                sha256 = {
                    x86_64 = "94b3497fa98f0ca3a2bf0a2d089349843bc2a2103096cc008d8b397576bb5325",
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

local function required_files()
    local windows = tostring(pkginfo.install_file()):match("%.zip$") ~= nil
    local files = {
        windows and "git-branchless.exe" or "git-branchless",
        "LICENSE-MIT", "LICENSE-APACHE", "README.md",
    }
    if windows then
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                           "git-branchless: xim:vcruntime payload directory is missing")
        local runtime_files = fs.files(crt .. "/bin")
        assert(#runtime_files > 0, "git-branchless: runtime provider inventory is empty")
        for _, src in ipairs(runtime_files) do
            files[#files + 1] = assert(src:gsub("\\", "/"):match("([^/]+)$"))
        end
        return files, runtime_files
    end
    return files
end

function installed()
    return payload.present(required_files())
end

function install()
    local files, runtime_files = required_files()
    local dir = pkginfo.install_dir()
    if runtime_files then
        payload.unpack{}
        for i, src in ipairs(runtime_files) do
            os.cp(src, dir .. "/" .. files[i + 4])
        end
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({"tar", "-xzf", pkginfo.install_file(), "-C", dir})
        shell.exec({"chmod", "+x", dir .. "/git-branchless"})
    end
    return payload.require(files)
end

function config()
    xvm.add("git-branchless", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("git-branchless")
    return true
end
