-- CHECKSUMS in upstream v0.4.1 covers both ZIP archives and extracted binaries;
-- the hashes below are the ZIP entries, not the similarly named binary entries.
-- Linux amd64/arm64 are static Go ELF (no interpreter or DT_NEEDED).
-- Upstream has no native Darwin/Windows ARM64 archive in this release.
package = {
    spec = "2",
    name = "websocketd",
    description = "Turn stdin/stdout programs into WebSocket servers",
    homepage = "https://websocketd.com",
    repo = "https://github.com/joewalnes/websocketd",
    docs = "https://github.com/joewalnes/websocketd#readme",
    authors = { "Joe Walnes and the websocketd team" },
    licenses = { "BSD-2-Clause" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "network", "tools" },
    keywords = { "websocket", "stdin", "stdout", "server" },
    programs = { "websocketd" },
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/joewalnes/websocketd/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/joewalnes/websocketd/releases/download/${tag}/websocketd-${version}-linux_amd64.zip",
                        aarch64 = "https://github.com/joewalnes/websocketd/releases/download/${tag}/websocketd-${version}-linux_arm64.zip",
                    },
                    macosx = {
                        x86_64 = "https://github.com/joewalnes/websocketd/releases/download/${tag}/websocketd-${version}-darwin_amd64.zip",
                    },
                    windows = {
                        x86_64 = "https://github.com/joewalnes/websocketd/releases/download/${tag}/websocketd-${version}-windows_amd64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        source = "https://github.com/joewalnes/websocketd/releases/download/v${version}/websocketd-${version}-${os}_${arch_alias}.zip",
        linux = {
            ["latest"] = { ref = "0.4.1" },
            ["0.4.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "7f3d70598cb6596328ab4193419515e220696f3451f05b8173156d28c324a113",
                    aarch64 = "f7f9d1a33453590593ddfe307b29e6f50a150928ed775e78e888735db32dafe8",
                },
            },
        },
        macosx = {
            source = "https://github.com/joewalnes/websocketd/releases/download/v${version}/websocketd-${version}-darwin_${arch_alias}.zip",
            ["latest"] = { ref = "0.4.1" },
            ["0.4.1"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = { x86_64 = "89c3e0ca010b256630a534eca788e45e338913921f3e1be74fb381e670a86c73" },
            },
        },
        windows = {
            ["latest"] = { ref = "0.4.1" },
            ["0.4.1"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = { x86_64 = "ae73e3711dfe2db54af04f2458ea6a397e5ffc566aaae5ab59e3bf1eaac1d555" },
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
    return { pkginfo.platform() == "windows" and "websocketd.exe" or "websocketd", "LICENSE", "README.md", "CHANGES" }
end

function installed()
    if payload.present(required_files()) then return pkginfo.version() end
    return false
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    if pkginfo.platform() == "windows" then
        payload.unpack({ extracted = archive:match("([^/]+)%.zip$") })
    else
        -- The POSIX ZIPs are flat too: unlike tarballs there is no root to move.
        local dir = pkginfo.install_dir()
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({ "unzip", "-q", "-o", archive, "-d", dir })
        shell.exec({ "chmod", "+x", dir .. "/websocketd" })
    end
    payload.require(required_files())
    return true
end

function config()
    xvm.add("websocketd", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("websocketd")
    return true
end
