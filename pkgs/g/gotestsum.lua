-- Official v1.13.0 archives: flat payloads on all six targets, including
-- Windows .tar.gz files. Hashes match the upstream checksums and asset digests.
-- Linux binaries are static. Go is optional: --raw-command accepts test2json
-- producers without a toolchain; normal `go test` usage needs a user-selected Go.
package = {
    spec = "2",
    name = "gotestsum",
    description = "Run Go tests with readable output, summaries, and JUnit XML reports",
    homepage = "https://github.com/gotestyourself/gotestsum",
    authors = {"gotestyourself contributors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/gotestyourself/gotestsum",
    docs = "https://github.com/gotestyourself/gotestsum#readme",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "testing", "cli"},
    keywords = {"go", "golang", "test", "junit", "gotestsum"},
    programs = {"gotestsum"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/gotestyourself/gotestsum/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/gotestyourself/gotestsum/releases/download/${tag}/gotestsum_${version}_linux_amd64.tar.gz",
                            aarch64 = "https://github.com/gotestyourself/gotestsum/releases/download/${tag}/gotestsum_${version}_linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/gotestyourself/gotestsum/releases/download/${tag}/gotestsum_${version}_darwin_amd64.tar.gz",
                            aarch64 = "https://github.com/gotestyourself/gotestsum/releases/download/${tag}/gotestsum_${version}_darwin_arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/gotestyourself/gotestsum/releases/download/${tag}/gotestsum_${version}_windows_amd64.tar.gz",
                            aarch64 = "https://github.com/gotestyourself/gotestsum/releases/download/${tag}/gotestsum_${version}_windows_arm64.tar.gz",
                        },
                    },
                    required = true,
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/gotestyourself/gotestsum/releases/download/v${version}/gotestsum_${version}_linux_${arch_alias}.tar.gz",
            latest = { ref = "1.13.0" },
            ["1.13.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "11ccddeaf708ef228889f9fe2f68291a75b27013ddfc3b18156e094f5f40e8ee",
                    aarch64 = "7644a4c5cd1bb978d56245aeab25a586ac5ac62adebed20a399548867c13499d",
                },
            },
        },
        macosx = {
            source = "https://github.com/gotestyourself/gotestsum/releases/download/v${version}/gotestsum_${version}_darwin_${arch_alias}.tar.gz",
            latest = { ref = "1.13.0" },
            ["1.13.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "99529350f4c7b780b1efc543ca0d9721b09f0a4228f0efa9281261f58fefa05a",
                    aarch64 = "509cb27aef747f48faf9bce424f59dcf79572c905204b990ee935bbfcc7fa0e9",
                },
            },
        },
        windows = {
            source = "https://github.com/gotestyourself/gotestsum/releases/download/v${version}/gotestsum_${version}_windows_${arch_alias}.tar.gz",
            latest = { ref = "1.13.0" },
            ["1.13.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "fd5a6dc69e46a0970593e70d85a7e75f16714e9c61d6d72ccc324eb82df5bb8a",
                    aarch64 = "72a59200f83b3204cd59fd417e384db0543c5511d7a9e38957e74a4035950943",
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

local function required_files(exe)
    return {exe, "LICENSE", "LICENSE.md", "README.md"}
end

function installed()
    return payload.present(required_files("gotestsum"))
        or payload.present(required_files("gotestsum.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if not os.isfile(archive) then error("gotestsum: archive not found: " .. archive) end
    local is_win = archive:find("_windows_", 1, true) ~= nil
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    -- These archives have no enclosing directory. Extract only this archive,
    -- never move files from the shared runtime extraction directory.
    if is_win then
        local root = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
        local tar = root .. "\\System32\\tar.exe"
        -- exec-quoting-ok: cmd.exe needs the system tar executable as its first token
        system.exec(tar .. " -xzf " .. shell.quote(winpath.native(archive))
            .. " -C " .. shell.quote(winpath.native(dir)))
    else
        shell.exec({"tar", "-xzf", archive, "-C", dir})
        shell.exec({"chmod", "+x", dir .. "/gotestsum"})
    end
    payload.require(required_files(is_win and "gotestsum.exe" or "gotestsum"))
    return true
end

function config()
    xvm.add("gotestsum", {bindir = pkginfo.install_dir()})
    return true
end

function uninstall()
    xvm.remove("gotestsum")
    return true
end
