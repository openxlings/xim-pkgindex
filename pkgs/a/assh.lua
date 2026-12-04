-- Official flat archives contain assh[.exe], LICENSE and README.md.
-- All six archives match both the upstream checksum manifest and GitHub digests.
-- Linux amd64 requires libc.so.6 (GLIBC_2.34); Linux arm64 is static.
-- macOS ships native Mach-O binaries; Windows PE imports only kernel32.dll.
-- SSH integration is opt-in: hooks never create or change SSH/user configuration.
package = {
    spec = "2",
    name = "assh",
    description = "Advanced SSH configuration manager with aliases and gateways",
    homepage = "https://github.com/moul/assh",
    repo = "https://github.com/moul/assh",
    docs = "https://github.com/moul/assh#readme",
    authors = { "moul" },
    licenses = { "MIT" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "cli", "network" },
    keywords = { "ssh", "config", "gateway", "alias" },
    programs = { "assh" },
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/moul/assh/releases",
            resources = {
                -- GLOBAL only: no equivalent-byte CN mirror has been verified.
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/moul/assh/releases/download/${tag}/assh_${version}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/moul/assh/releases/download/${tag}/assh_${version}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/moul/assh/releases/download/${tag}/assh_${version}_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/moul/assh/releases/download/${tag}/assh_${version}_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/moul/assh/releases/download/${tag}/assh_${version}_windows_amd64.tar.gz",
                        aarch64 = "https://github.com/moul/assh/releases/download/${tag}/assh_${version}_windows_arm64.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            deps = {
                build = { "xim:patchelf@0.19.3" },
                runtime = { "xim:glibc@>=2.39" },
            },
            source = "https://github.com/moul/assh/releases/download/v${version}/assh_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.17.4" },
            ["2.17.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "1c98bebe05251724693d6ae7ec911f62e16c955cc09453b14c6c29601b1a372b",
                    aarch64 = "926effa94b2de72e168390ba2db8626b44c9176ed15a6af21b8bdb11fe643763",
                },
            },
        },
        macosx = {
            source = "https://github.com/moul/assh/releases/download/v${version}/assh_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.17.4" },
            ["2.17.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "5ff4da4ddd5b9d4279f20bb1092ca7397a791b3188db2904a73ba906b16766af",
                    aarch64 = "f49c0eaceaf3aaf2f1a0e8e91e2424ccf3cc57d49819b4416a2673d9a25e148e",
                },
            },
        },
        windows = {
            source = "https://github.com/moul/assh/releases/download/v${version}/assh_${version}_windows_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.17.4" },
            ["2.17.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "d0b4e3eeed0ebc0285da39b6d65b41110cff89c5957b946309026298288a5300",
                    aarch64 = "abd5be34c95dc356633f3efde329d5d829dfac6a5f057d8328ec7491618699e4",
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
import("xim.pkgindex.winpath")

local function required_files(exe)
    return { exe, "LICENSE", "README.md" }
end

function installed()
    return payload.present(required_files("assh"))
        or payload.present(required_files("assh.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    assert(archive ~= "" and os.isfile(archive), "assh: archive not found: " .. archive)
    local dir = pkginfo.install_dir()
    local windows = archive:gsub("\\", "/"):match("_windows_") ~= nil
    os.tryrm(dir)
    fs.mkdir_p(dir)
    -- Flat tarballs have no wrapper directory for payload.unpack to move.
    -- Extract only this archive, never the shared download directory.
    if windows then
        local root = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
        -- exec-quoting-ok: cmd.exe must see the absolute system tar as the first token.
        system.exec(string.format('%s\\System32\\tar.exe -xzf "%s" -C "%s"',
            root, winpath.native(archive), winpath.native(dir)))
    else
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
    end
    payload.require(required_files(windows and "assh.exe" or "assh"))
    return true
end

function config()
    xvm.add("assh", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("assh")
    return true
end
