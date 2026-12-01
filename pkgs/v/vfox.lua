-- Official v1.1.0 archives, verified against checksums.txt, GitHub asset
-- digests, and all six downloaded archive layouts on 2026-12-01.
-- Each archive has a vfox_<version>_<os>_<arch>/ root. Completions stay
-- inside the payload; shell activation and SDK/plugin installation are opt-in.
package = {
    spec = "2",
    name = "vfox",
    description = "Cross-platform SDK version manager; shell activation remains an explicit user action",
    homepage = "https://vfox.dev",
    authors = {"Han Li", "vfox contributors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/version-fox/vfox",
    docs = "https://vfox.dev/guides/quick-start.html",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "development"},
    keywords = {"vfox", "sdk", "version-manager", "runtime"},
    programs = {"vfox"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/version-fox/vfox/releases",
            resources = {
                GLOBAL = { required = true, url = {
                    linux = {
                        x86_64 = "https://github.com/version-fox/vfox/releases/download/${tag}/vfox_${version}_linux_x86_64.tar.gz",
                        aarch64 = "https://github.com/version-fox/vfox/releases/download/${tag}/vfox_${version}_linux_aarch64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/version-fox/vfox/releases/download/${tag}/vfox_${version}_macos_x86_64.tar.gz",
                        aarch64 = "https://github.com/version-fox/vfox/releases/download/${tag}/vfox_${version}_macos_aarch64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/version-fox/vfox/releases/download/${tag}/vfox_${version}_windows_x86_64.zip",
                        aarch64 = "https://github.com/version-fox/vfox/releases/download/${tag}/vfox_${version}_windows_aarch64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/version-fox/vfox/releases/download/v${version}/vfox_${version}_linux_${arch}.tar.gz",
            ["latest"] = { ref = "1.1.0" },
            ["1.1.0"] = { sha256 = {
                x86_64 = "3b33c3c468b27bc17aecf0d6d3af24fe49fe204972984904a136a47b402a0ee4",
                aarch64 = "e702e057dfe588200727dfb3cf786d181b13f015cbcc9e13679a3edcfd07e430",
            } },
        },
        macosx = {
            source = "https://github.com/version-fox/vfox/releases/download/v${version}/vfox_${version}_macos_${arch}.tar.gz",
            ["latest"] = { ref = "1.1.0" },
            ["1.1.0"] = { sha256 = {
                x86_64 = "ac4bcda2224a0f8aedf35e3ae22454dc97cf79b69899f43ef6519255a0feb7f6",
                aarch64 = "9beb733ad636966c6d410c768407c63ffb350106eb23a8151d6fc80b9e84248e",
            } },
        },
        windows = {
            source = "https://github.com/version-fox/vfox/releases/download/v${version}/vfox_${version}_windows_${arch}.zip",
            ["latest"] = { ref = "1.1.0" },
            ["1.1.0"] = { sha256 = {
                x86_64 = "1bbec8fffddbb62de0d93030c3f6203c69680662bc65257ca4a5e611cb607d0a",
                aarch64 = "67bf5c8b3bde5c1b3fc06dcaa460db9bb1dc9fc587b467d1dc96205377767465",
            } },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.log")
import("xim.pkgindex.payload")

local function required_files(ext)
    return {
        "vfox" .. ext, "LICENSE", "README.md",
        "completions/bash_autocomplete",
        "completions/powershell_autocomplete.ps1",
        "completions/vfox.fish", "completions/zsh_autocomplete",
    }
end

function installed()
    return payload.present(required_files(""))
        or payload.present(required_files(".exe"))
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local root = archive:match("([^/]+)%.tar%.gz$") or archive:match("([^/]+)%.zip$")
    assert(root, "vfox: unsupported archive: " .. archive)
    payload.unpack{ extracted = root, strip = 1 }
    return payload.require(required_files(archive:match("%.zip$") and ".exe" or ""))
end

function config()
    xvm.add("vfox", { bindir = pkginfo.install_dir() })
    log.info("vfox: shell activation is an explicit user action; no SDKs or plugins were installed")
    return true
end

function uninstall()
    xvm.remove("vfox")
    return true
end
