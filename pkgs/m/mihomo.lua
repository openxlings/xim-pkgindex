-- Official v1.19.34 binaries: amd64-v1 is GOAMD64=v1, not the upstream
-- unqualified amd64 asset (GOAMD64=v3). ARM64 uses the baseline arm64 build.
-- POSIX assets are single gzip-compressed executables, not tarballs; Windows
-- ZIPs contain one CPU-suffixed .exe. No geodata/config/service is installed.
-- License follows the tagged LICENSE/README, not the default-branch API label.
package = {
    spec = "2",
    name = "mihomo",
    description = "Rule-based network proxy core with multiple protocol support",
    homepage = "https://github.com/MetaCubeX/mihomo",
    repo = "https://github.com/MetaCubeX/mihomo",
    docs = "https://wiki.metacubex.one/",
    authors = {"MetaCubeX contributors"},
    maintainers = {"MetaCubeX"},
    licenses = {"GPL-3.0-only"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "network"},
    keywords = {"mihomo", "proxy", "network", "clash"},
    programs = {"mihomo"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/MetaCubeX/mihomo/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/MetaCubeX/mihomo/releases/download/${tag}/mihomo-linux-amd64-v1-${tag}.gz",
                        aarch64 = "https://github.com/MetaCubeX/mihomo/releases/download/${tag}/mihomo-linux-arm64-${tag}.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/MetaCubeX/mihomo/releases/download/${tag}/mihomo-darwin-amd64-v1-${tag}.gz",
                        aarch64 = "https://github.com/MetaCubeX/mihomo/releases/download/${tag}/mihomo-darwin-arm64-${tag}.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/MetaCubeX/mihomo/releases/download/${tag}/mihomo-windows-amd64-v1-${tag}.zip",
                        aarch64 = "https://github.com/MetaCubeX/mihomo/releases/download/${tag}/mihomo-windows-arm64-${tag}.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/MetaCubeX/mihomo/releases/download/v${version}/mihomo-linux-${arch_alias}-v${version}.gz",
            ["latest"] = { ref = "1.19.34" },
            ["1.19.34"] = {
                arch_alias = { x86_64 = "amd64-v1", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "0c07340a01408d033dda4088ea2a4c1e4d82aeed7b2f84f7c046e93b6ff3290c",
                    aarch64 = "daaf78a6240a282cdfd75bcbf98fe321f6bd52765cc29e79f344191198f0b50f",
                },
            },
        },
        macosx = {
            source = "https://github.com/MetaCubeX/mihomo/releases/download/v${version}/mihomo-darwin-${arch_alias}-v${version}.gz",
            ["latest"] = { ref = "1.19.34" },
            ["1.19.34"] = {
                arch_alias = { x86_64 = "amd64-v1", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "84af3a9ffd4699e02f14b89859c58b4fc380f6a2135037c6e88e6822347ae657",
                    aarch64 = "1a7a20eca63fbbaec90137717465bfde488d0db2a3a79b8fadebf9b2545b6e4c",
                },
            },
        },
        windows = {
            source = "https://github.com/MetaCubeX/mihomo/releases/download/v${version}/mihomo-windows-${arch_alias}-v${version}.zip",
            ["latest"] = { ref = "1.19.34" },
            ["1.19.34"] = {
                arch_alias = { x86_64 = "amd64-v1", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "703e325bfeee582f874b06d054eaae55ab7c194645d1835411685aafa85da5ea",
                    aarch64 = "076cb04a21377675bcf009b8d1dd83006ce2464aa537e37bce1faf6d3504f554",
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

function installed()
    return payload.present({ "mihomo" }) or payload.present({ "mihomo.exe" })
end

function install()
    local archive = tostring(pkginfo.install_file() or ""):gsub("\\", "/")
    if archive == "" then error("mihomo: install_file is empty") end
    local dir = pkginfo.install_dir()
    local windows = archive:match("%.zip$") ~= nil
    local exe = windows and "mihomo.exe" or "mihomo"
    local target = dir .. "/" .. exe
    if windows then
        local stem = archive:match("([^/]+)$"):gsub("%.zip$", "")
        local original = stem:gsub("%-v" .. pkginfo.version():gsub("%.", "%%.") .. "$", "") .. ".exe"
        payload.unpack{ extracted = stem }
        os.mv(dir .. "/" .. original, target)
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        local unpacked = archive:gsub("%.gz$", "")
        if unpacked ~= archive and os.isfile(unpacked) then
            os.mv(unpacked, target)
        elseif archive:match("%.gz$") and os.isfile(archive) then
            system.exec(string.format([[sh -c 'gzip -dc "$1" > "$2"' _ "%s" "%s"]], archive, target))
        elseif os.isfile(archive) then
            os.mv(archive, target)
        else
            error("mihomo: archive not found: " .. archive)
        end
        system.exec(string.format('chmod +x "%s"', target))
    end
    payload.require({ exe })
    return true
end

function config()
    xvm.add("mihomo", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("mihomo")
    return true
end
