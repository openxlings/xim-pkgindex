-- ov: feature-rich terminal pager, distributed as official flat ZIP archives.
-- v0.55.0: all six archives were downloaded and checked against upstream
-- ov_0.55.0_checksums.txt and GitHub release asset SHA256 digests. Each contains
-- ov[.exe], LICENSE, README.md, ov.yaml and ov-less.yaml; keep them together.
-- Both Linux executables are static Go binaries (no dynamic section).
package = {
    spec = "2",
    name = "ov",
    description = "Feature-rich terminal pager with search, filtering and column views",
    homepage = "https://noborus.github.io/ov/",
    repo = "https://github.com/noborus/ov",
    docs = "https://noborus.github.io/ov/",
    authors = {"Noboru Saito"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "cli"},
    keywords = {"pager", "terminal", "less", "logs"},
    programs = {"ov"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/noborus/ov/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/noborus/ov/releases/download/${tag}/ov_${version}_linux_amd64.zip",
                            aarch64 = "https://github.com/noborus/ov/releases/download/${tag}/ov_${version}_linux_arm64.zip",
                        },
                        macosx = {
                            x86_64 = "https://github.com/noborus/ov/releases/download/${tag}/ov_${version}_darwin_amd64.zip",
                            aarch64 = "https://github.com/noborus/ov/releases/download/${tag}/ov_${version}_darwin_arm64.zip",
                        },
                        windows = {
                            x86_64 = "https://github.com/noborus/ov/releases/download/${tag}/ov_${version}_windows_amd64.zip",
                            aarch64 = "https://github.com/noborus/ov/releases/download/${tag}/ov_${version}_windows_arm64.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/noborus/ov/releases/download/v${version}/ov_${version}_linux_${arch_alias}.zip",
            ["latest"] = { ref = "0.55.0" },
            ["0.55.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "1f96c964fbba48b000ee4cba6ac9ba6d8ba322e0ccdcc2052501b96b4a989838",
                    aarch64 = "0e5912383ae65af84be274f26fc920d0f493b237d1256123c1d1384a2e5e542f",
                },
            },
        },
        macosx = {
            source = "https://github.com/noborus/ov/releases/download/v${version}/ov_${version}_darwin_${arch_alias}.zip",
            ["latest"] = { ref = "0.55.0" },
            ["0.55.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "f890c73abbfa00c99a7a4403461682c2723506b1595646daed34ec07410bb06e",
                    aarch64 = "2e75f70004d55ba1957a0db5040009ef7d1fb6fa60f4423418ea8355d0bb02c9",
                },
            },
        },
        windows = {
            source = "https://github.com/noborus/ov/releases/download/v${version}/ov_${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "0.55.0" },
            ["0.55.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "505dec78254094f8a5612b8fa7e6a6a42bdf4dc37c42a0d4dbd16bd62a57a8a4",
                    aarch64 = "d01e637fef5b67940e23f385dce3359eda9b5d9477d2188bec1271c7d8742d41",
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
    return {exe, "LICENSE", "README.md", "ov.yaml", "ov-less.yaml"}
end

function installed()
    return payload.present(required_files("ov"))
        or payload.present(required_files("ov.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then error("ov: install_file is empty") end
    local normalized = archive:gsub("\\", "/")
    local parent = normalized:match("^(.*)/[^/]+$") or "."
    local windows = normalized:match("_windows_") ~= nil
    local exe = windows and "ov.exe" or "ov"
    local dir = pkginfo.install_dir()

    os.tryrm(dir)
    if windows then
        payload.unpack{}
    else
        fs.mkdir_p(dir)
        if os.isfile(archive) then
            system.exec(string.format('unzip -q -o "%s" -d "%s"', normalized, dir))
        else
            -- Some clients remove the archive after extracting its flat files.
            for _, file in ipairs(required_files(exe)) do
                if os.isfile(parent .. "/" .. file) then
                    os.mv(parent .. "/" .. file, dir .. "/" .. file)
                end
            end
        end
        system.exec(string.format('chmod +x "%s"', dir .. "/" .. exe))
    end
    payload.require(required_files(exe))
    return true
end

function config()
    xvm.add("ov", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("ov")
    return true
end
