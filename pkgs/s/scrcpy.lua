-- Official portable archives include the matching scrcpy-server and adb.
-- Keep adb private: android-platform-tools owns the public adb/fastboot shims,
-- and its Windows archive does not provide a native aarch64 variant.
package = {
    spec = "2",
    name = "scrcpy",
    description = "Display and control Android devices over USB or TCP/IP",
    homepage = "https://github.com/Genymobile/scrcpy",
    repo = "https://github.com/Genymobile/scrcpy",
    docs = "https://github.com/Genymobile/scrcpy/tree/master/doc",
    authors = {"Genymobile", "Romain Vimont"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tool", "android"},
    keywords = {"scrcpy", "android", "screen", "mirror", "adb"},
    programs = {"scrcpy"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/Genymobile/scrcpy/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/Genymobile/scrcpy/releases/download/${tag}/scrcpy-linux-x86_64-v${version}.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/Genymobile/scrcpy/releases/download/${tag}/scrcpy-macos-x86_64-v${version}.tar.gz",
                        aarch64 = "https://github.com/Genymobile/scrcpy/releases/download/${tag}/scrcpy-macos-aarch64-v${version}.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/Genymobile/scrcpy/releases/download/${tag}/scrcpy-win64-v${version}.zip",
                        aarch64 = "https://github.com/Genymobile/scrcpy/releases/download/${tag}/scrcpy-winarm64-v${version}.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            -- The portable client needs glibc >= 2.35 and libudev; the bundled
            -- adb also needs libgcc_s. xlings supplies the runtime closure.
            deps = { runtime = {"xim:glibc@>=2.35", "xim:libudev", "xim:gcc-runtime@15.1.0"} },
            source = "https://github.com/Genymobile/scrcpy/releases/download/v${version}/scrcpy-linux-${arch}-v${version}.tar.gz",
            ["latest"] = { ref = "5.0.1" },
            ["5.0.1"] = {
                sha256 = {
                    x86_64 = "9f969d30cc574816077edecda65719c1c70b0aee1df1ba5fa00779ac07b8fd6e",
                },
            },
        },
        macosx = {
            source = "https://github.com/Genymobile/scrcpy/releases/download/v${version}/scrcpy-macos-${arch}-v${version}.tar.gz",
            ["latest"] = { ref = "5.0.1" },
            ["5.0.1"] = {
                sha256 = {
                    x86_64 = "31a5467a9e907f162b093267cbbab1276b15c6e709c2ea8159566a8d165beb50",
                    aarch64 = "33611e51977a8289e2e124b220f727895181ef2eb9060e0987a4dc2db9cf0d6b",
                },
            },
        },
        windows = {
            source = "https://github.com/Genymobile/scrcpy/releases/download/v${version}/scrcpy-${arch_alias}-v${version}.zip",
            ["latest"] = { ref = "5.0.1" },
            ["5.0.1"] = {
                arch_alias = { x86_64 = "win64", aarch64 = "winarm64" },
                sha256 = {
                    x86_64 = "b12a2c4ee8be317422451fc7dcf8ee20a71b5ea7ef9ad73ddd825a25316227a5",
                    aarch64 = "16c3fc2068df64946f670e3504b4752073ebae47a416a45b46e79a5ab19c689b",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files(windows)
    if windows then
        return {"scrcpy.exe", "scrcpy-server", "adb.exe", "AdbWinApi.dll",
                "AdbWinUsbApi.dll", "SDL3.dll", "avcodec-63.dll", "avformat-63.dll",
                "avutil-61.dll", "swresample-7.dll", "libusb-1.0.dll",
                "scrcpy.png", "disconnected.png"}
    end
    return {"scrcpy", "scrcpy-server", "adb", "scrcpy.png", "disconnected.png"}
end

function installed()
    return payload.present(required_files(os.isfile(pkginfo.install_dir() .. "/scrcpy.exe")))
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local filename = archive:match("([^/]+)$") or ""
    local stem = filename:gsub("%.tar%.gz$", ""):gsub("%.zip$", "")
    local v = "-v" .. pkginfo.version()
    payload.unpack{
        extracted = {stem, "scrcpy-linux-x86_64" .. v,
                     "scrcpy-macos-x86_64" .. v, "scrcpy-macos-aarch64" .. v,
                     "scrcpy-win64" .. v, "scrcpy-winarm64" .. v},
        strip = 1,
    }
    return payload.require(required_files(filename:match("%.zip$") ~= nil))
end

function config()
    xvm.add("scrcpy", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("scrcpy")
    return true
end
