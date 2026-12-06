-- Upstream calls this version beta even though GitHub marks its release non-prerelease.
-- Manual updates: the pinned updater's tag grammar cannot preserve beta-release
-- in ${version}; extracting just 0.4.13 would misrepresent the published version.
package = {
    spec = "2",
    name = "sshwifty",
    description = "Web-based SSH and Telnet client with an embedded browser interface",
    homepage = "https://github.com/nirui/sshwifty",
    repo = "https://github.com/nirui/sshwifty",
    docs = "https://github.com/nirui/sshwifty#readme",
    authors = { "Ni Rui" },
    licenses = { "AGPL-3.0-or-later" },
    type = "package",
    archs = { "x86_64", "aarch64", "x86" },
    status = "dev",
    categories = { "tools", "network" },
    keywords = { "ssh", "telnet", "webssh", "terminal" },
    programs = { "sshwifty" },
    xvm_enable = true,
    ci = { mirror = true },
    xpm = {
        source = "https://github.com/nirui/sshwifty/releases/download/${version}-prebuild/sshwifty_${version}_${os}_${arch_alias}.tar.gz",
        linux = {
            ["latest"] = { ref = "0.4.13-beta-release" },
            ["0.4.13-beta-release"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64", x86 = "386" },
                sha256 = {
                    x86_64 = "3876aa25594241e08627a818d914ee10f9a38407bef638cf8d470aa3b369429d",
                    aarch64 = "a535c9123e463e51cfa0d2c293d686cf6f2c9f0c82ba849dd8772a505c4d5e90",
                    x86 = "26daad2983404694f5be48d0ce28967d0c16a3164e98ac27edd7057adf859435",
                },
            },
        },
        macosx = {
            source = "https://github.com/nirui/sshwifty/releases/download/${version}-prebuild/sshwifty_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.4.13-beta-release" },
            ["0.4.13-beta-release"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = { x86_64 = "d3786a24c1280e2afb502fa783e048ffaafe3e9893371862c8fcd311ddbeedac" },
            },
        },
        windows = {
            ["latest"] = { ref = "0.4.13-beta-release" },
            ["0.4.13-beta-release"] = {
                arch_alias = { x86_64 = "amd64", x86 = "386" },
                sha256 = {
                    x86_64 = "eaef6ea18d1f58d1ed2c2517f8822fc65c329fd3a7aea4b1dbef8b2cd342d0db",
                    x86 = "98e7348cc5b321b3cbce4b689f34a850fd465e29f51fe5adc6bf6e424a7d71bb",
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
    return { exe, "LICENSE.md", "README.md", "DEPENDENCIES.md", "Note",
             "sshwifty.conf.example.json", "preset.example.json", "src",
             "GPG.asc", "SUM.sha512" }
end

function installed()
    if payload.present(required_files("sshwifty"))
        or payload.present(required_files("sshwifty.exe")) then
        return pkginfo.version()
    end
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    local target, arch = archive:match("_([%w]+)_([%w]+)%.tar%.gz$")
    assert(target and arch, "sshwifty: unrecognized upstream archive: " .. archive)
    local suffix = target == "windows" and ".exe" or ""
    os.tryrm(dir)
    fs.mkdir_p(dir)
    -- The published tarballs are flat; never move the shared extraction parent.
    if target == "windows" then
        local tar = winpath.native(os.getenv("SystemRoot") or "C:\\Windows") .. "\\System32\\tar.exe"
        -- exec-quoting-ok: system tar.exe is the first cmd.exe token, as in libs/payload.lua; keep it unquoted.
        system.exec(string.format('%s -xzf "%s" -C "%s"', tar,
                                 winpath.native(archive), winpath.native(dir)))
    else
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
    end
    os.mv(dir .. "/sshwifty_" .. target .. "_" .. arch .. suffix,
          dir .. "/sshwifty" .. suffix)
    payload.require(required_files("sshwifty" .. suffix))
    return true
end

function config()
    xvm.add("sshwifty", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("sshwifty")
    return true
end
