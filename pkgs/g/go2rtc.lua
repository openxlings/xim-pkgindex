-- Official archives contain one platform-named executable and no configuration.
-- FFmpeg-backed sources/transcoding require a separately provisioned FFmpeg;
-- this package neither downloads FFmpeg nor starts go2rtc or writes user config.
package = {
    spec = "2",
    name = "go2rtc",
    description = "Camera streaming gateway with WebRTC, RTSP and restreaming support",
    homepage = "https://github.com/AlexxIT/go2rtc",
    repo = "https://github.com/AlexxIT/go2rtc",
    docs = "https://github.com/AlexxIT/go2rtc#readme",
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "multimedia"},
    keywords = {"go2rtc", "camera", "webrtc", "rtsp", "streaming"},
    programs = {"go2rtc"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/AlexxIT/go2rtc/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/AlexxIT/go2rtc/releases/download/v${version}/go2rtc_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/AlexxIT/go2rtc/releases/download/v${version}/go2rtc_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/AlexxIT/go2rtc/releases/download/v${version}/go2rtc_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/AlexxIT/go2rtc/releases/download/v${version}/go2rtc_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/AlexxIT/go2rtc/releases/download/v${version}/go2rtc_win64.zip",
                        aarch64 = "https://github.com/AlexxIT/go2rtc/releases/download/v${version}/go2rtc_win_arm64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/AlexxIT/go2rtc/releases/download/v${version}/go2rtc_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.10.0" },
            ["1.10.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "345d02a82ccd36028d98ef821cdc50cedabe919710c0d7506a86ed0e397d179b",
                    aarch64 = "8951fda217fd637969b9936c8fc49ab2392e87fea6979b2ee99b755a70a8399d",
                },
            },
        },
        macosx = {
            source = "https://github.com/AlexxIT/go2rtc/releases/download/v${version}/go2rtc_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.10.0" },
            ["1.10.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "a3beaa83b66c66f53e8558e345928486bc44c211723be4933db7606d36480d59",
                    aarch64 = "637090072bef360f373de716e5db8764f609282b871e2efaf942d2e5504fac2b",
                },
            },
        },
        windows = {
            source = "https://github.com/AlexxIT/go2rtc/releases/download/v${version}/go2rtc_${arch_alias}.zip",
            ["latest"] = { ref = "1.10.0" },
            ["1.10.0"] = {
                arch_alias = { x86_64 = "win64", aarch64 = "win_arm64" },
                sha256 = {
                    x86_64 = "59a5db8a77f6c364ec0ff604d42d3bc39455d7bdde344569753d62750bd20a8b",
                    aarch64 = "0e5daf970a17f146e8a5a31466e06e47f7d3f63a09bb5b1caf2a8427b0c2f911",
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

function installed()
    return payload.present({ "go2rtc" }) or payload.present({ "go2rtc.exe" })
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local dir = pkginfo.install_dir()
    local windows = archive:match("%.zip$") ~= nil
    local source
    local target = windows and "go2rtc.exe" or "go2rtc"
    if windows then
        payload.unpack{}
        source = archive:find("_arm64", 1, true)
            and "go2rtc_windows_arm64.exe" or "go2rtc_windows_amd64.exe"
    else
        source = archive:match("([^/]+)%.tar%.gz$")
        assert(source, "go2rtc: unexpected archive name: " .. archive)
        os.tryrm(dir)
        fs.mkdir_p(dir)
        -- These tarballs are flat files, not directories payload.unpack can move.
        shell.exec({ "tar", "-xzf", archive, "-C", dir })
    end
    payload.require({ source })
    os.mv(dir .. "/" .. source, dir .. "/" .. target)
    if not windows then shell.exec({ "chmod", "+x", dir .. "/" .. target }) end
    payload.require({ target })
    return true
end

function config()
    xvm.add("go2rtc", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("go2rtc")
    return true
end
