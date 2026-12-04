-- ghq shells out to Git to inspect local repositories. Keep support on the
-- Linux/Windows x86_64 targets with an indexed xim:git runtime provider; do not
-- fall back to a host Git installation on unsupported targets.
package = {
    spec = "2",
    name = "ghq",
    description = "Remote repository manager for organizing local Git clones",
    homepage = "https://github.com/x-motemen/ghq",
    authors = {"motemen"},
    maintainers = {"x-motemen"},
    licenses = {"MIT"},
    repo = "https://github.com/x-motemen/ghq",
    docs = "https://github.com/x-motemen/ghq#readme",
    type = "package",
    archs = {"x86_64"},
    status = "stable",
    categories = {"git", "tools"},
    keywords = {"ghq", "git", "repository", "clone", "management"},
    programs = {"ghq"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/x-motemen/ghq/releases",
            resources = { GLOBAL = { url = {
                linux = {
                    x86_64 = "https://github.com/x-motemen/ghq/releases/download/${tag}/ghq_linux_amd64.zip",
                },
                windows = {
                    x86_64 = "https://github.com/x-motemen/ghq/releases/download/${tag}/ghq_windows_amd64.zip",
                },
            } } },
        },
    },
    xpm = {
        source = "https://github.com/x-motemen/ghq/releases/download/v${version}/ghq_${os}_${arch_alias}.zip",
        linux = {
            deps = { runtime = {"xim:git"} },
            latest = { ref = "1.12.0" },
            ["1.12.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "160e4430014f67eceea4aa899e9dcd8c09e3944d90902ed96fd6cac916f8aad6",
                },
            },
        },
        windows = {
            deps = { runtime = {"xim:git"} },
            latest = { ref = "1.12.0" },
            ["1.12.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "1525c69728ced46ccf7ed364c8daf7ea12b25b3ee63881e6da0e8584c8ca3159",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function executable(archive)
    if archive:find("_windows_", 1, true) then
        return "ghq.exe"
    end
    return "ghq"
end

local function required_files(exe)
    return {exe, "LICENSE", "CREDITS", "README.adoc", "CHANGELOG.md"}
end

local function extracted_directory(archive)
    local normalized = archive:gsub("\\", "/")
    local name = normalized:match("([^/]+)%.zip$")
    if not name then
        error("ghq: expected a zip archive, got " .. archive)
    end
    return name
end

function installed()
    local archive = tostring(pkginfo.install_file() or "")
    return payload.present(required_files(executable(archive)))
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if not os.isfile(archive) then
        error("ghq: archive missing at " .. archive)
    end

    local exe = executable(archive)
    payload.unpack({extracted = extracted_directory(archive), strip = 1})
    if exe == "ghq" then
        system.exec(string.format('chmod +x "%s"', pkginfo.install_dir() .. "/" .. exe))
    end
    return payload.require(required_files(exe))
end

function config()
    xvm.add("ghq", {bindir = pkginfo.install_dir()})
    return true
end

function uninstall()
    xvm.remove("ghq")
    return true
end
