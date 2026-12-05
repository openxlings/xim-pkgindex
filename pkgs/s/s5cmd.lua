-- Official flat archives: the executable, LICENSE, README.md and CHANGELOG.md.
-- Versions are maintained manually so archive layouts and offline behavior are
-- reviewed on upgrades; no unpublished mirror or automatic update is assumed.
package = {
    spec = "2",
    name = "s5cmd",
    description = "Parallel S3 and local filesystem command-line tool",
    homepage = "https://github.com/peak/s5cmd",
    authors = {"Peak and contributors"},
    maintainers = {"peak"},
    licenses = {"MIT"},
    repo = "https://github.com/peak/s5cmd",
    docs = "https://github.com/peak/s5cmd/blob/master/README.md",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools"},
    keywords = {"s5cmd", "s3", "storage", "filesystem", "parallel"},
    programs = {"s5cmd"},
    xvm_enable = true,
    xpm = {
        linux = {
            source = "https://github.com/peak/s5cmd/releases/download/v${version}/s5cmd_${version}_Linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.3.0" },
            ["2.3.0"] = {
                arch_alias = { x86_64 = "64bit", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "de0fdbfa3aceae55e069ba81a0fc17b2026567637603734a387b2fca06c299b4",
                    aarch64 = "1439f0d00ecedcd2a2f1f2c6749bbb0152b2257bf5086f29646ec8ae38798e24",
                },
            },
        },
        macosx = {
            source = "https://github.com/peak/s5cmd/releases/download/v${version}/s5cmd_${version}_macOS-${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.3.0" },
            ["2.3.0"] = {
                arch_alias = { x86_64 = "64bit", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "df6f76f6d317c4d051ad083219ed36eb8d8e5ebc55ceeeb91f5e66cdc3ac71fb",
                    aarch64 = "ae007bc96276f498ae3c1fb017e57630cf93ef260cfe7e97b365522e240c973f",
                },
            },
        },
        windows = {
            source = "https://github.com/peak/s5cmd/releases/download/v${version}/s5cmd_${version}_Windows-${arch_alias}.zip",
            ["latest"] = { ref = "2.3.0" },
            ["2.3.0"] = {
                arch_alias = { x86_64 = "64bit", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "9d8a98c1d9f6284c6d54aeec3daeb5f1412fd101850ae756c1e70dd8ffe52166",
                    aarch64 = "0d99ce0cbf4a266e7fd9b3cd2682384fb7b432754eb52f17f9a9f7cbe6bcca55",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files(exe)
    return { exe, "LICENSE", "README.md", "CHANGELOG.md" }
end

function installed()
    return payload.present(required_files("s5cmd"))
        or payload.present(required_files("s5cmd.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    if archive:match("%.zip$") then
        payload.unpack{}
        payload.require(required_files("s5cmd.exe"))
    else
        -- xlings extracts flat tarballs beside the downloaded archive.
        local parent = archive:match("^(.*)/[^/]+$") or "."
        local dir = pkginfo.install_dir()
        fs.mkdir_p(dir)
        for _, file in ipairs(required_files("s5cmd")) do
            os.mv(parent .. "/" .. file, dir .. "/" .. file)
        end
        payload.require(required_files("s5cmd"))
    end
    return true
end

function config()
    xvm.add("s5cmd", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("s5cmd")
    return true
end
