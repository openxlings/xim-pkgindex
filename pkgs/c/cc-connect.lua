package = {
    spec = "1",

    name = "cc-connect",
    description = "Bridge local AI coding agents (Claude Code, Codex, Cursor, Gemini CLI, etc.) to messaging platforms (Feishu, Slack, Telegram, Discord, ...)",
    homepage = "https://github.com/chenhg5/cc-connect",
    maintainers = {"chenhg5"},
    licenses = {"MIT"},
    repo = "https://github.com/chenhg5/cc-connect",
    ci = { mirror = true },
    docs = "https://github.com/chenhg5/cc-connect#readme",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "ai-agent", "tools"},
    keywords = {"claude-code", "ai", "agent", "feishu", "lark", "slack", "messaging-bridge"},

    programs = {"cc-connect"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/chenhg5/cc-connect/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/chenhg5/cc-connect/releases/download/v${version}/cc-connect-v${version}-linux-amd64.tar.gz",
                            aarch64 = "https://github.com/chenhg5/cc-connect/releases/download/v${version}/cc-connect-v${version}-linux-arm64.tar.gz",
                        },
                        macosx = "https://github.com/chenhg5/cc-connect/releases/download/v${version}/cc-connect-v${version}-darwin-arm64.tar.gz",
                        windows = "https://github.com/chenhg5/cc-connect/releases/download/v${version}/cc-connect-v${version}-windows-amd64.zip",
                    },
                    required = true,
                },
            },
        },
    },

    xpm = {
        linux = {

            ["latest"] = { ref = "1.5.3" },
            ["1.5.0"] = {
                x86_64 = {
                    url = "https://github.com/chenhg5/cc-connect/releases/download/v1.5.0/cc-connect-v1.5.0-linux-amd64.tar.gz",
                    sha256 = "72859035a1ee011b710204fc508de711838f919eb2ae6f104f1ddb3e5cd8ca87",
                },
                aarch64 = {
                    url = "https://github.com/chenhg5/cc-connect/releases/download/v1.5.0/cc-connect-v1.5.0-linux-arm64.tar.gz",
                    sha256 = "360916e64c81714b4b295905b7aa95a62d3b5bfba0fb306f29a4560224d07ca3",
                },
                revision = 1,
            },
            ["1.3.3-beta.1"] = {
                x86_64 = {
                    url = "https://github.com/chenhg5/cc-connect/releases/download/v1.3.3-beta.1/cc-connect-v1.3.3-beta.1-linux-amd64.tar.gz",
                    sha256 = "8e54e56e9018258fa27f6509c7744313704ad26b093f467c7a458e46f41c07bf",
                },
                aarch64 = {
                    url = "https://github.com/chenhg5/cc-connect/releases/download/v1.3.3-beta.1/cc-connect-v1.3.3-beta.1-linux-arm64.tar.gz",
                    sha256 = "74e6b7b5c2aed0cb1124daa0387ddd5ad2376b024e675edcba67a21b8a0c9c6c",
                },
                revision = 1,
            },
            ["1.3.2"] = {
                x86_64 = {
                    url = "https://github.com/chenhg5/cc-connect/releases/download/v1.3.2/cc-connect-v1.3.2-linux-amd64.tar.gz",
                    sha256 = "4ed25a62166c1a3a7c41eb3320d9b90172c56749aec5b88d36380829e4c8a182",
                },
                aarch64 = {
                    url = "https://github.com/chenhg5/cc-connect/releases/download/v1.3.2/cc-connect-v1.3.2-linux-arm64.tar.gz",
                    sha256 = "90e491ee8ea8054b01c6152db72e286b0a6eb491db9babbdf570af2f8700c53e",
                },
                revision = 1,
            },
            ["1.5.3"] = {
                x86_64 = {
                    url = "https://github.com/chenhg5/cc-connect/releases/download/v1.5.3/cc-connect-v1.5.3-linux-amd64.tar.gz",
                    sha256 = "bb52caa4d3c601cfa41eece75819623423ce02a8dd554779913040a943fff358",
                },
                aarch64 = {
                    url = "https://github.com/chenhg5/cc-connect/releases/download/v1.5.3/cc-connect-v1.5.3-linux-arm64.tar.gz",
                    sha256 = "b08104a83fd005abd00c3b5f745ef0b7690d5a61f2711b49b0a1703815ce9e18",
                },
                revision = 1,
            },
        },
        macosx = {

            ["latest"] = { ref = "1.5.3" },
            ["1.5.0"] = {
                url = "https://github.com/chenhg5/cc-connect/releases/download/v1.5.0/cc-connect-v1.5.0-darwin-arm64.tar.gz",
                sha256 = "458e7f1e783e87352fa402732d2b2da5072bbda286ec0fbd4dc01ed37b2084ce",
            },
            ["1.3.3-beta.1"] = {
                url = "https://github.com/chenhg5/cc-connect/releases/download/v1.3.3-beta.1/cc-connect-v1.3.3-beta.1-darwin-arm64.tar.gz",
                sha256 = "4ae6cdabbebe487abba66899707f614f497a6a8f732a16c961228151d261c515",
            },
            ["1.3.2"] = {
                url = "https://github.com/chenhg5/cc-connect/releases/download/v1.3.2/cc-connect-v1.3.2-darwin-arm64.tar.gz",
                sha256 = "f03153feef8e46c606d0097a491e92448289fe3b91b70cba0b05f8740dfafe95",
            },
            ["1.5.3"] = {
                url = "https://github.com/chenhg5/cc-connect/releases/download/v1.5.3/cc-connect-v1.5.3-darwin-arm64.tar.gz",
                sha256 = "a3bc1a7ab38acd6fbcddb05abf66c38f195c4bc129ecd7c9ff237897a6965159",
            },
        },
        windows = {

            ["latest"] = { ref = "1.5.3" },
            ["1.5.0"] = {
                url = "https://github.com/chenhg5/cc-connect/releases/download/v1.5.0/cc-connect-v1.5.0-windows-amd64.zip",
                sha256 = "1d0fdeffa6118ab0a942a3c3918930685bd7d4caef5d7311b0d8f605fad95763",
            },
            ["1.3.3-beta.1"] = {
                url = "https://github.com/chenhg5/cc-connect/releases/download/v1.3.3-beta.1/cc-connect-v1.3.3-beta.1-windows-amd64.zip",
                sha256 = "445c6206a2432adbdf00eb83289349c6db179f64f9626bb9a0004c619044b95f",
            },
            ["1.3.2"] = {
                url = "https://github.com/chenhg5/cc-connect/releases/download/v1.3.2/cc-connect-v1.3.2-windows-amd64.zip",
                sha256 = "88cbc4cbc3cfddb826e4b2030f4a34afd60b55dfc642d27ad2932d0b53cf5623",
            },
            ["1.5.3"] = {
                url = "https://github.com/chenhg5/cc-connect/releases/download/v1.5.3/cc-connect-v1.5.3-windows-amd64.zip",
                sha256 = "311b2e92a0301c2bdbbdf49e506fe7ed866554279b9088b03ecb526f020cda0b",
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.fs")

-- Archive layout: every platform's archive contains a single file at top
-- level named `cc-connect-v<ver>-<os>-<arch>` (or `.exe` on Windows). We
-- rename to a clean `cc-connect` / `cc-connect.exe` so callers don't have
-- to know the build triple.
function install()
    os.tryrm(pkginfo.install_dir())
    os.mkdir(pkginfo.install_dir())

    local download_dir = path.directory(pkginfo.install_file())
    local ver = pkginfo.version()
    local src, dst
    if is_host("windows") then
        src = path.join(download_dir, "cc-connect-v" .. ver .. "-windows-amd64.exe")
        dst = path.join(pkginfo.install_dir(), "cc-connect.exe")
    elseif is_host("macosx") then
        src = path.join(download_dir, "cc-connect-v" .. ver .. "-darwin-arm64")
        dst = path.join(pkginfo.install_dir(), "cc-connect")
    else
        local arch = pkginfo.arch() == "aarch64" and "arm64" or "amd64"
        src = path.join(download_dir, "cc-connect-v" .. ver .. "-linux-" .. arch)
        dst = path.join(pkginfo.install_dir(), "cc-connect")
    end
    assert(os.isfile(src), "cc-connect: the archive has no " .. path.filename(src))
    os.mv(src, dst)
    if not is_host("windows") then
        fs.chmod(dst, "+x")
    end
    return true
end

function config()
    xvm.add("cc-connect", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("cc-connect")
    return true
end
