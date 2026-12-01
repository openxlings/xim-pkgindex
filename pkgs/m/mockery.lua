-- Official v3.9.2 archives are flat: mockery[.exe], LICENSE and README.md.
-- SHA256s verified against checksum.txt and all six downloaded archives.
-- Linux binaries are static; Windows imports only kernel32.dll; macOS uses
-- system libraries. Generating mocks requires the project's Go SDK on PATH;
-- version, init and showconfig do not. Go is a user-provided development
-- toolchain prerequisite and is not automatically installed by this package.
package = {
    spec = "2",
    name = "mockery",
    description = "Generate mock implementations of Go interfaces",
    homepage = "https://vektra.github.io/mockery/",
    authors = {"vektra", "mockery contributors"},
    licenses = {"BSD-3-Clause"},
    repo = "https://github.com/vektra/mockery",
    docs = "https://vektra.github.io/mockery/latest/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"development", "tools"},
    keywords = {"go", "golang", "mock", "testing", "generator"},
    programs = {"mockery"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/vektra/mockery/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/vektra/mockery/releases/download/${tag}/mockery_${version}_Linux_x86_64.tar.gz",
                            aarch64 = "https://github.com/vektra/mockery/releases/download/${tag}/mockery_${version}_Linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/vektra/mockery/releases/download/${tag}/mockery_${version}_Darwin_x86_64.tar.gz",
                            aarch64 = "https://github.com/vektra/mockery/releases/download/${tag}/mockery_${version}_Darwin_arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/vektra/mockery/releases/download/${tag}/mockery_${version}_Windows_x86_64.tar.gz",
                            aarch64 = "https://github.com/vektra/mockery/releases/download/${tag}/mockery_${version}_Windows_arm64.tar.gz",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/vektra/mockery/releases/download/v${version}/mockery_${version}_Linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "3.9.2" },
            ["3.9.2"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "cdb339d5cc71edd1683f0c60a98d987b3cced062b5b8ea460951d978e68785ec",
                    aarch64 = "1f92dc5b0c9adef1c423298a3ead843faa92f507fc4244f4a95464a62e8fed1f",
                },
            },
        },
        macosx = {
            source = "https://github.com/vektra/mockery/releases/download/v${version}/mockery_${version}_Darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "3.9.2" },
            ["3.9.2"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "ba381c2f5fe5bdee45a446902d9a9a70b08182fdce93bb1bfbbb2af62ed6b4ac",
                    aarch64 = "9891afe0b5917a07a8acf5970996a05e4968e51cefdfb36ae4eb464846bdac0b",
                },
            },
        },
        windows = {
            source = "https://github.com/vektra/mockery/releases/download/v${version}/mockery_${version}_Windows_${arch_alias}.tar.gz",
            ["latest"] = { ref = "3.9.2" },
            ["3.9.2"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "901a1cab85b9d435f51c054bfb86328b45115b8b8cd2dfd8a5b26fbcd2b4a355",
                    aarch64 = "11d1a34f3d680de963c9f4b02a00de96a85afa9d6ad88e0f217da625f6a51d67",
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

local function required_files()
    local archive = tostring(pkginfo.install_file() or "")
    local windows = os.getenv("OS") == "Windows_NT" or archive:find("_Windows_", 1, true)
    return { windows and "mockery.exe" or "mockery", "LICENSE", "README.md" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    local dir = pkginfo.install_dir()
    local files = required_files()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    if os.isfile(archive) then
        if files[1] == "mockery.exe" then
            local root = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
            -- exec-quoting-ok: cmd.exe needs the system tar executable unquoted.
            system.exec(string.format('%s\\System32\\tar.exe -xzf "%s" -C "%s"',
                root, winpath.native(archive), winpath.native(dir)))
        else
            shell.exec({"tar", "-xzf", archive, "-C", dir})
        end
    else
        -- xlings may already have extracted a flat archive beside install_file.
        -- Move only this release's files, never the entire shared cache directory.
        local parent = archive:gsub("\\", "/"):match("^(.*)/[^/]+$") or "."
        for _, name in ipairs(files) do
            local src = parent .. "/" .. name
            if not os.isfile(src) then error("mockery: missing extracted file " .. src) end
            os.mv(src, dir .. "/" .. name)
        end
    end
    payload.require(files)
    if files[1] == "mockery" then
        shell.exec({"chmod", "+x", dir .. "/mockery"})
    end
    return true
end

function config()
    xvm.add("mockery", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("mockery")
    return true
end
