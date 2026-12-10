-- Goss - server validation tool (goss-org/goss).
--
-- Verified 2026-11-30 against upstream release v0.4.10.  The official
-- release page publishes GitHub asset SHA256 digests and goss_0.4.10_SHA256SUMS;
-- every declared archive matched both sources and the downloaded bytes:
--   linux/x86_64   goss_0.4.10_linux_x86_64.tar.gz  26e365428946294bcec0c61d867bb3c8349f39feb3d0e6f59084e98632785cc7
--   linux/aarch64  goss_0.4.10_linux_arm64.tar.gz   90a59612b4d67d9f1a9038634c000790136bb82526a69de1e81ac075c2f6d2c6
--   macosx/x86_64  goss_0.4.10_darwin_x86_64.tar.gz 71d12ae057a929d278146ba38ca80aa1cf7159daf055d1b0065e49bb7f5d6b4a
--   macosx/aarch64 goss_0.4.10_darwin_arm64.tar.gz  3e5b0ff38ef1b005ee8c5e048cf8d44d700ae7529628f210bd60bff2adaf3e34
--   windows/x86_64 goss_0.4.10_windows_x86_64.zip  d4627639a75d52c26436add069553dbdae9fc4045dd832f26c70736f2f26f458
-- Each archive contains goss, LICENSE, and README.md at its root.  The Linux
-- binaries are static ELF64 (x86-64/aarch64), the macOS binaries are Mach-O
-- 64-bit, and the Windows binary is PE32+ x86-64.  Upstream has no Windows
-- aarch64 asset; dgoss/dcgoss/kgoss are intentionally not included.
package = {
    spec = "2",

    name = "goss",
    description = "Quick and easy server validation tool",
    homepage = "https://github.com/goss-org/goss",
    authors = {"Goss Authors"},
    maintainers = {"goss-org"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/goss-org/goss",
    docs = "https://github.com/goss-org/goss#readme",

    ci = { mirror = true },

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"devops", "testing", "cli"},
    keywords = {"goss", "validation", "server", "testing", "devops"},

    programs = {"goss"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/goss-org/goss/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/goss-org/goss/releases/download/${tag}/goss_${version}_linux_x86_64.tar.gz",
                            aarch64 = "https://github.com/goss-org/goss/releases/download/${tag}/goss_${version}_linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/goss-org/goss/releases/download/${tag}/goss_${version}_darwin_x86_64.tar.gz",
                            aarch64 = "https://github.com/goss-org/goss/releases/download/${tag}/goss_${version}_darwin_arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/goss-org/goss/releases/download/${tag}/goss_${version}_windows_x86_64.zip",
                        },
                    },
                    required = true,
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/goss-org/goss/releases/download/v${version}/goss_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.4.10" },
            ["0.4.10"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "26e365428946294bcec0c61d867bb3c8349f39feb3d0e6f59084e98632785cc7",
                    aarch64 = "90a59612b4d67d9f1a9038634c000790136bb82526a69de1e81ac075c2f6d2c6",
                },
            },
        },
        macosx = {
            source = "https://github.com/goss-org/goss/releases/download/v${version}/goss_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.4.10" },
            ["0.4.10"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "71d12ae057a929d278146ba38ca80aa1cf7159daf055d1b0065e49bb7f5d6b4a",
                    aarch64 = "3e5b0ff38ef1b005ee8c5e048cf8d44d700ae7529628f210bd60bff2adaf3e34",
                },
            },
        },
        windows = {
            source = "https://github.com/goss-org/goss/releases/download/v${version}/goss_${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "0.4.10" },
            ["0.4.10"] = {
                arch_alias = { x86_64 = "x86_64" },
                sha256 = {
                    x86_64 = "d4627639a75d52c26436add069553dbdae9fc4045dd832f26c70736f2f26f458",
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

local function required_files(exe)
    return { exe, "LICENSE", "README.md" }
end

function installed()
    return payload.present(required_files("goss"))
        or payload.present(required_files("goss.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then
        error("goss: install_file is empty")
    end

    local dir = pkginfo.install_dir()
    local normalized = archive:gsub("\\\\", "/")
    local is_win = normalized:match("%.zip$") ~= nil

    os.tryrm(dir)
    fs.mkdir_p(dir)

    if is_win then
        payload.unpack{}
    else
        if not os.isfile(archive) then
            error("goss: archive not found: " .. archive)
        end
        system.exec(string.format([[tar -xzf "%s" -C "%s"]], normalized, dir))
        if os.isfile(dir .. "/goss") then
            system.exec(string.format([[chmod +x "%s"]], dir .. "/goss"))
        end
    end

    payload.require(required_files(is_win and "goss.exe" or "goss"))
    return true
end

function config()
    xvm.add("goss", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("goss")
    return true
end
