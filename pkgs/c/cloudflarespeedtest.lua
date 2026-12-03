-- Official v2.3.5 archives; all six SHA256s match GitHub release asset digests.
-- Linux amd64/arm64 are static Go ELFs (no PT_INTERP or DT_NEEDED).
-- Preserve upstream's cwd semantics: -f defaults to ./ip.txt, -o to ./result.csv.
-- Use an explicit -f path (including the bundled ipv6.txt for IPv6), or -ip.
-- No wrapper changes cwd, and the bundled hosts/proxy scripts are never executed.
-- Smoke tests use -h, which includes the version; -v performs a network update check.
package = {
    spec = "2",
    name = "cloudflarespeedtest",
    description = "Measure CDN IP latency and download speed with CloudflareSpeedTest",
    homepage = "https://github.com/XIU2/CloudflareSpeedTest",
    authors = {"XIU2"},
    maintainers = {"https://github.com/XIU2/CloudflareSpeedTest"},
    licenses = {"GPL-3.0"},
    repo = "https://github.com/XIU2/CloudflareSpeedTest",
    docs = "https://github.com/XIU2/CloudflareSpeedTest#readme",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "tools"},
    keywords = {"cloudflare", "cdn", "speedtest", "latency", "cfst"},
    programs = {"cfst"},
    xvm_enable = true,

    -- Only the authoritative upstream is declared; no mirror has been verified.
    extensions = {
        autoupdate = {
            source = "https://github.com/XIU2/CloudflareSpeedTest/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/XIU2/CloudflareSpeedTest/releases/download/${tag}/cfst_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/XIU2/CloudflareSpeedTest/releases/download/${tag}/cfst_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/XIU2/CloudflareSpeedTest/releases/download/${tag}/cfst_darwin_amd64.zip",
                        aarch64 = "https://github.com/XIU2/CloudflareSpeedTest/releases/download/${tag}/cfst_darwin_arm64.zip",
                    },
                    windows = {
                        x86_64 = "https://github.com/XIU2/CloudflareSpeedTest/releases/download/${tag}/cfst_windows_amd64.zip",
                        aarch64 = "https://github.com/XIU2/CloudflareSpeedTest/releases/download/${tag}/cfst_windows_arm64.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/XIU2/CloudflareSpeedTest/releases/download/v${version}/cfst_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.3.5" },
            ["2.3.5"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "c4c8fc76b4e1bf2bdb5ced8b765956d82dda7bc4eb59df5c04053f0f7db98d90",
                    aarch64 = "0ac992fcf24d4684caed33620deb9b83ce82f32d2418dc1f90be490ce5900300",
                },
            },
        },
        macosx = {
            source = "https://github.com/XIU2/CloudflareSpeedTest/releases/download/v${version}/cfst_darwin_${arch_alias}.zip",
            ["latest"] = { ref = "2.3.5" },
            ["2.3.5"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "66ce3ae89430e851cab9710d54b6d91324e0aae255f0c92a91072d57724561d5",
                    aarch64 = "0623f6d24c939e3d3716f556f4d39c7b8781cf6600ee838a1b64e6b2fe4609dc",
                },
            },
        },
        windows = {
            source = "https://github.com/XIU2/CloudflareSpeedTest/releases/download/v${version}/cfst_windows_${arch_alias}.zip",
            ["latest"] = { ref = "2.3.5" },
            ["2.3.5"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "67d06a0c68b7fd6998d5e6abea1dbf850cac2c19c5d8c5980aa32fc7aba1ff5f",
                    aarch64 = "84db1fd918fbc4e6fc1fc127681b24810dfdb4b31aa22374e5e129c6ec529573",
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

local function required_files()
    local windows = tostring(pkginfo.install_file()):match("cfst_windows_") ~= nil
    return { windows and "cfst.exe" or "cfst", "ip.txt", "ipv6.txt" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local dir = pkginfo.install_dir()
    if archive:match("%.zip$") then
        -- Flat archives have no extracted root to move. Windows bsdtar rejects
        -- the upstream Chinese documentation filename; .NET ZipFile handles it.
        os.tryrm(dir)
        fs.mkdir_p(dir)
        if archive:match("cfst_windows_") then
            local source = winpath.native(archive):gsub("'", "''")
            local destination = winpath.native(dir):gsub("'", "''")
            system.exec(string.format(
                [[powershell -NoProfile -NonInteractive -Command "$ErrorActionPreference = 'Stop'; Add-Type -AssemblyName System.IO.Compression.FileSystem; [System.IO.Compression.ZipFile]::ExtractToDirectory('%s', '%s')"]],
                source, destination))
        else
            system.exec(string.format('/usr/bin/ditto -x -k "%s" "%s"', archive, dir))
        end
    else
        local stem = archive:match("([^/]+)$"):gsub("%.tar%.gz$", "")
        payload.unpack({ extracted = stem })
    end
    local files = required_files()
    payload.require(files)
    if files[1] == "cfst" then
        system.exec(string.format('chmod +x "%s/cfst"', pkginfo.install_dir()))
    end
    return true
end

function config()
    local files = required_files()
    xvm.add("cfst", { bindir = pkginfo.install_dir(), alias = files[1] })
    return true
end

function uninstall()
    xvm.remove("cfst")
    return true
end
