package = {
    spec = "2",
    name = "spotify-player",
    description = "A configurable terminal Spotify player",
    homepage = "https://github.com/aome510/spotify-player",
    repo = "https://github.com/aome510/spotify-player",
    docs = "https://github.com/aome510/spotify-player#readme",
    licenses = {"MIT"},

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"audio", "music", "cli", "tools"},
    keywords = {"spotify", "music", "terminal", "player"},
    programs = {"spotify_player"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/aome510/spotify-player/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/aome510/spotify-player/releases/download/${tag}/spotify_player-x86_64-unknown-linux-gnu.tar.gz",
                            aarch64 = "https://github.com/aome510/spotify-player/releases/download/${tag}/spotify_player-aarch64-unknown-linux-gnu.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/aome510/spotify-player/releases/download/${tag}/spotify_player-x86_64-apple-darwin.tar.gz",
                            aarch64 = "https://github.com/aome510/spotify-player/releases/download/${tag}/spotify_player-aarch64-apple-darwin.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/aome510/spotify-player/releases/download/${tag}/spotify_player-x86_64-pc-windows-msvc.zip",
                        },
                    },
                    required = true,
                },
            },
        },
    },

    xpm = {
        linux = {
            ["latest"] = { ref = "0.25.2" },
            ["0.25.2"] = {
                x86_64 = {
                    url = "https://github.com/aome510/spotify-player/releases/download/v0.25.2/spotify_player-x86_64-unknown-linux-gnu.tar.gz",
                    sha256 = "08b572e0ec4b93418ade1d99703dbd0d2bdd14061babd36ea001153d749a1f4c",
                },
                aarch64 = {
                    url = "https://github.com/aome510/spotify-player/releases/download/v0.25.2/spotify_player-aarch64-unknown-linux-gnu.tar.gz",
                    sha256 = "05fc52a25ecdf12c554f3fd567f3caef9e3604df2e49538fff7598b2003a26bb",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "0.25.2" },
            ["0.25.2"] = {
                x86_64 = {
                    url = "https://github.com/aome510/spotify-player/releases/download/v0.25.2/spotify_player-x86_64-apple-darwin.tar.gz",
                    sha256 = "9b7c6fde406c9caa341e1b6f5041627b941f8f7f9f8733b004af8470a2f83937",
                },
                aarch64 = {
                    url = "https://github.com/aome510/spotify-player/releases/download/v0.25.2/spotify_player-aarch64-apple-darwin.tar.gz",
                    sha256 = "082de0ed83120804b3e1c2b91b9c21e37dfa111c51593847f52e1a40b6fb9b55",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "0.25.2" },
            ["0.25.2"] = {
                x86_64 = {
                    url = "https://github.com/aome510/spotify-player/releases/download/v0.25.2/spotify_player-x86_64-pc-windows-msvc.zip",
                    sha256 = "5ddd441c1572c09c84a253b6fb2a63beb64627a785a88328d2e438a5c29432c9",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.libxpkg.system")
import("xim.libxpkg.log")

local function quote(value)
    return "'" .. value:gsub("'", "'\\''") .. "'"
end

local function executable_name()
    local archive = tostring(pkginfo.install_file())
    return archive:match("%.zip$") and "spotify_player.exe" or "spotify_player"
end

function installed()
    return payload.present({"spotify_player"}) or payload.present({"spotify_player.exe"})
end

function install()
    local archive = tostring(pkginfo.install_file())
    local is_windows = archive:match("%.zip$") ~= nil

    if is_windows then
        payload.unpack{}
    else
        local dir = pkginfo.install_dir()
        os.tryrm(dir)
        os.mkdir(dir)
        system.exec("tar -xzf " .. quote(archive) .. " -C " .. quote(dir))
    end

    payload.require({executable_name()})
    return true
end

function config()
    xvm.add("spotify_player", { bindir = pkginfo.install_dir() })
    log.info("Spotify API credentials may be needed on first run; see the upstream authentication guide: https://github.com/aome510/spotify-player#authentication")
    return true
end

function uninstall()
    xvm.remove("spotify_player")
    return true
end
