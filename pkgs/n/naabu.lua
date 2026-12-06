-- Naabu - fast TCP/UDP port scanner from ProjectDiscovery.
--
-- Verified 2026-12-02 against upstream v2.7.0 and naabu-checksums.txt.
-- The published Linux musl archive is dynamically linked to the musl loader
-- (/lib/ld-musl-x86_64.so.1), so it is intentionally not used: the glibc
-- Linux archives are the supported Linux resources and need only the host's
-- glibc (no libpcap dependency is present in the ELF dynamic section).
-- Archives are flat zips containing naabu (or naabu.exe), LICENSE.md, README.md.
package = {
    spec = "2",
    name = "naabu",
    description = "Fast TCP/UDP port scanner written in Go",
    homepage = "https://github.com/projectdiscovery/naabu",
    authors = {"ProjectDiscovery"},
    licenses = {"MIT"},
    repo = "https://github.com/projectdiscovery/naabu",
    docs = "https://docs.projectdiscovery.io/tools/naabu/overview",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"security", "network", "scanning", "cli", "tools"},
    keywords = {"naabu", "port scanner", "tcp", "udp", "recon", "security"},
    programs = {"naabu"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/projectdiscovery/naabu/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/projectdiscovery/naabu/releases/download/${tag}/naabu_${version}_linux_amd64.zip",
                            aarch64 = "https://github.com/projectdiscovery/naabu/releases/download/${tag}/naabu_${version}_linux_arm64.zip",
                        },
                        macosx = {
                            x86_64 = "https://github.com/projectdiscovery/naabu/releases/download/${tag}/naabu_${version}_macOS_amd64.zip",
                            aarch64 = "https://github.com/projectdiscovery/naabu/releases/download/${tag}/naabu_${version}_macOS_arm64.zip",
                        },
                        windows = {
                            x86_64 = "https://github.com/projectdiscovery/naabu/releases/download/${tag}/naabu_${version}_windows_amd64.zip",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/projectdiscovery/naabu/releases/download/v${version}/naabu_${version}_linux_${arch_alias}.zip",
            ["latest"] = { ref = "2.8.0" },
            ["2.7.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "0cc77c0ca32d2f519ffbaa7665bb0e7c88c40753ab22f03551d453a1a823e9f0",
                    aarch64 = "e88af9bbfd777e2ffab6f84696747ba74de98fafeda882c078d158a610dbd86e",
                },
                revision = 1,
            },
            ["2.8.0"] = {
                x86_64 = {
                    url = "https://github.com/projectdiscovery/naabu/releases/download/v2.8.0/naabu_2.8.0_linux_amd64.zip",
                    sha256 = "6b93fd5d512fc571398cc1c3aae47afcd8573741a4cb9245ff6b30e88700b2e7",
                },
                aarch64 = {
                    url = "https://github.com/projectdiscovery/naabu/releases/download/v2.8.0/naabu_2.8.0_linux_arm64.zip",
                    sha256 = "855d3d383183ff9d8549f889cfb4c0530882942973d1dfa7a19d34c0345901dc",
                },
            },
        },
        macosx = {
            source = "https://github.com/projectdiscovery/naabu/releases/download/v${version}/naabu_${version}_macOS_${arch_alias}.zip",
            ["latest"] = { ref = "2.8.0" },
            ["2.7.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "97eed2223ba5bc0958621569dc92e8c4c257ec3d3ee3c1a9baddf23f152eb825",
                    aarch64 = "25caf00cfbba2b36aa5285c7605909e2bb668dac98729ba939ad3061df9551cf",
                },
                revision = 1,
            },
            ["2.8.0"] = {
                x86_64 = {
                    url = "https://github.com/projectdiscovery/naabu/releases/download/v2.8.0/naabu_2.8.0_macOS_amd64.zip",
                    sha256 = "340acac0dfc54e0f6eca9ee371dade2d37bf10c70174807845971081e64f6a1f",
                },
                aarch64 = {
                    url = "https://github.com/projectdiscovery/naabu/releases/download/v2.8.0/naabu_2.8.0_macOS_arm64.zip",
                    sha256 = "1dddd4c93416643fcdf7c553cb49bd31c9108d00a391fd2bdfc92e448e081e0e",
                },
            },
        },
        windows = {
            source = "https://github.com/projectdiscovery/naabu/releases/download/v${version}/naabu_${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "2.8.0" },
            ["2.7.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "57f014880ec4d8cfe9d23d7a185d1b478f7867fc6f5fef63be1af835a4c5639a",
                },
                revision = 1,
            },
            ["2.8.0"] = {
                x86_64 = {
                    url = "https://github.com/projectdiscovery/naabu/releases/download/v2.8.0/naabu_2.8.0_windows_amd64.zip",
                    sha256 = "ac93f42a05882be3c15dd19e367cd0776ca083af5f9ba1777b0b34c225207ef3",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

local function is_windows()
    local archive = tostring(pkginfo.install_file() or ""):gsub("\\\\", "/")
    return archive:lower():match("windows") ~= nil
end

local function required_files()
    if is_windows() then
        return {"naabu.exe", "LICENSE.md", "README.md"}
    end
    return {"naabu", "LICENSE.md", "README.md"}
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then
        error("naabu: install_file is empty")
    end
    local dir = pkginfo.install_dir()
    local files = required_files()
    os.tryrm(dir)
    if is_windows() then
        payload.unpack{}
    else
        fs.mkdir_p(dir)
        shell.exec({"unzip", "-q", "-o", archive, "-d", dir})
        shell.exec({"chmod", "+x", dir .. "/naabu"})
    end
    return payload.require(files)
end

function config()
    xvm.add("naabu", {bindir = pkginfo.install_dir()})
    return true
end

function uninstall()
    xvm.remove("naabu")
    return true
end
