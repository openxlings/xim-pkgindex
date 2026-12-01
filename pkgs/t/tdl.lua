-- Official v0.20.4 archives are flat: tdl[.exe], LICENSE and both READMEs.
-- Hashes verified against upstream tdl_checksums.txt; Linux builds are static Go.
package = {
    spec = "2",
    name = "tdl",
    description = "Telegram toolkit for downloading, uploading and forwarding files",
    homepage = "https://docs.iyear.me/tdl/",
    repo = "https://github.com/iyear/tdl",
    docs = "https://docs.iyear.me/tdl/",
    authors = {"iyear"},
    maintainers = {"https://github.com/iyear/tdl/graphs/contributors"},
    licenses = {"AGPL-3.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools"},
    keywords = {"telegram", "download", "upload", "cli"},
    programs = {"tdl"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/iyear/tdl/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/iyear/tdl/releases/download/${tag}/tdl_Linux_64bit.tar.gz",
                        aarch64 = "https://github.com/iyear/tdl/releases/download/${tag}/tdl_Linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/iyear/tdl/releases/download/${tag}/tdl_MacOS_64bit.tar.gz",
                        aarch64 = "https://github.com/iyear/tdl/releases/download/${tag}/tdl_MacOS_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/iyear/tdl/releases/download/${tag}/tdl_Windows_64bit.zip",
                        aarch64 = "https://github.com/iyear/tdl/releases/download/${tag}/tdl_Windows_arm64.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/iyear/tdl/releases/download/v${version}/tdl_Linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.20.4" },
            ["0.20.4"] = {
                arch_alias = { x86_64 = "64bit", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "be251adca3ff96c14fd0417f179e9ff119b8073ed3b3c0ac6fe43ec05ebbda77",
                    aarch64 = "d51f9f5d018a5dde6e208dbf27f61439aec30fc61b349e1363af5a3a576ec357",
                },
            },
        },
        macosx = {
            source = "https://github.com/iyear/tdl/releases/download/v${version}/tdl_MacOS_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.20.4" },
            ["0.20.4"] = {
                arch_alias = { x86_64 = "64bit", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e9c41d70a706e301666e8973cf08c9cb711ba9c11ed0711c8a113835e2fc4e41",
                    aarch64 = "7ea79e68c3f46a5dccdbd0356220a3a689cc00d715fbce9dcabde7f18bb99365",
                },
            },
        },
        windows = {
            source = "https://github.com/iyear/tdl/releases/download/v${version}/tdl_Windows_${arch_alias}.zip",
            ["latest"] = { ref = "0.20.4" },
            ["0.20.4"] = {
                arch_alias = { x86_64 = "64bit", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "3f219779c07a4be628c34491b9910c18a3b0a0ca0b0aa4f283bb83ab33b007c8",
                    aarch64 = "70d933fb511ffc96f22ee0f896e64e2d1921ba108c527fdf5f4a82c66c4b8ec7",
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
    return { exe, "LICENSE", "README.md", "README_zh.md" }
end

function installed()
    return payload.present(required_files("tdl"))
        or payload.present(required_files("tdl.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    local windows = archive:match("%.zip$") ~= nil
    local dir = pkginfo.install_dir()
    if windows then
        payload.unpack{}
    else
        if not os.isfile(archive) then
            error("tdl: archive not found: " .. archive)
        end
        os.tryrm(dir)
        fs.mkdir_p(dir)
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
        system.exec(string.format('chmod +x "%s/tdl"', dir))
    end
    payload.require(required_files(windows and "tdl.exe" or "tdl"))
    return true
end

function config()
    xvm.add("tdl", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("tdl")
    return true
end
