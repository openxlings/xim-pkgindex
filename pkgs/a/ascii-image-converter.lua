-- Official v1.13.1 archives each contain one platform/architecture directory.
-- All six SHA256 values were checked against upstream sha256_checksums.txt
-- and downloaded release assets. Linux amd64 needs libc/libpthread; arm64 is static.
package = {
    spec = "2",
    name = "ascii-image-converter",
    description = "Convert images into terminal ASCII art with optional colors and braille",
    homepage = "https://github.com/TheZoraiz/ascii-image-converter",
    repo = "https://github.com/TheZoraiz/ascii-image-converter",
    docs = "https://github.com/TheZoraiz/ascii-image-converter#readme",
    authors = { "TheZoraiz" },
    licenses = { "Apache-2.0" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "cli" },
    keywords = { "ascii", "image", "converter", "braille" },
    programs = { "ascii-image-converter" },
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/TheZoraiz/ascii-image-converter/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/TheZoraiz/ascii-image-converter/releases/download/${tag}/ascii-image-converter_Linux_amd64_64bit.tar.gz",
                        aarch64 = "https://github.com/TheZoraiz/ascii-image-converter/releases/download/${tag}/ascii-image-converter_Linux_arm64_64bit.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/TheZoraiz/ascii-image-converter/releases/download/${tag}/ascii-image-converter_macOS_amd64_64bit.tar.gz",
                        aarch64 = "https://github.com/TheZoraiz/ascii-image-converter/releases/download/${tag}/ascii-image-converter_macOS_arm64_64bit.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/TheZoraiz/ascii-image-converter/releases/download/${tag}/ascii-image-converter_Windows_amd64_64bit.zip",
                        aarch64 = "https://github.com/TheZoraiz/ascii-image-converter/releases/download/${tag}/ascii-image-converter_Windows_arm64_64bit.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/TheZoraiz/ascii-image-converter/releases/download/v${version}/ascii-image-converter_Linux_${arch_alias}_64bit.tar.gz",
            deps = {
                runtime = { "xim:glibc" },
                -- patchelf 0.18.0 corrupts this older Go ELF when extending RPATH.
                build = { "xim:patchelf@0.19.3" },
            },
            ["latest"] = { ref = "1.13.1" },
            ["1.13.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "5652d8b7ba9efa71837c473d32d223a8a77264bc6e003ae311719a8644df3c56",
                    aarch64 = "7b50c9ff641fb8f10e330aa7c4ce047feb6ac0ba3ceaa7df5674e1974439fd71",
                },
            },
        },
        macosx = {
            source = "https://github.com/TheZoraiz/ascii-image-converter/releases/download/v${version}/ascii-image-converter_macOS_${arch_alias}_64bit.tar.gz",
            ["latest"] = { ref = "1.13.1" },
            ["1.13.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "3ca820c138d55372a491921a4dfe01a02058d391b32cfc31708052e409b9a810",
                    aarch64 = "e9c63fa4f3f7ce927c7188be03d94fc70590488df1213f880b17d29e9fb3b8c0",
                },
            },
        },
        windows = {
            source = "https://github.com/TheZoraiz/ascii-image-converter/releases/download/v${version}/ascii-image-converter_Windows_${arch_alias}_64bit.zip",
            ["latest"] = { ref = "1.13.1" },
            ["1.13.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "f1695fe93fafaf44b23ccc8470a4cdd4f60dba4ec8d04be5c17bffc7c8324e9b",
                    aarch64 = "4a4f27f3aeda9ab5d71c91c77c82ac7c9ff9050ebeaaab67e417ee87454d9152",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files(exe)
    return { exe, "LICENSE.txt", "README.md" }
end

function installed()
    return payload.present(required_files("ascii-image-converter"))
        or payload.present(required_files("ascii-image-converter.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local name = archive:match("([^/]+)$")
    local windows = name:match("%.zip$") ~= nil
    local root = name:gsub("%.tar%.gz$", ""):gsub("%.zip$", "")
    payload.unpack{ extracted = root, strip = 1 }
    payload.require(required_files(windows and "ascii-image-converter.exe" or "ascii-image-converter"))
    return true
end

function config()
    xvm.add("ascii-image-converter", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("ascii-image-converter")
    return true
end
