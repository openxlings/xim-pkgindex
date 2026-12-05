-- Official v7.15.6 archives contain one version/platform directory and one CLI.
-- Upstream publishes Windows amd64 only; no Windows ARM64 asset is available.
package = {
    spec = "2",
    name = "oauth2-proxy",
    description = "Reverse proxy with OAuth 2.0 and OpenID Connect authentication",
    homepage = "https://oauth2-proxy.github.io/oauth2-proxy/",
    repo = "https://github.com/oauth2-proxy/oauth2-proxy",
    docs = "https://oauth2-proxy.github.io/oauth2-proxy/configuration/overview/",
    maintainers = {"oauth2-proxy"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "network", "security"},
    keywords = {"oauth2", "openid", "authentication", "proxy"},
    programs = {"oauth2-proxy"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/oauth2-proxy/oauth2-proxy/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/oauth2-proxy/oauth2-proxy/releases/download/${tag}/oauth2-proxy-${tag}.linux-amd64.tar.gz",
                            aarch64 = "https://github.com/oauth2-proxy/oauth2-proxy/releases/download/${tag}/oauth2-proxy-${tag}.linux-arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/oauth2-proxy/oauth2-proxy/releases/download/${tag}/oauth2-proxy-${tag}.darwin-amd64.tar.gz",
                            aarch64 = "https://github.com/oauth2-proxy/oauth2-proxy/releases/download/${tag}/oauth2-proxy-${tag}.darwin-arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/oauth2-proxy/oauth2-proxy/releases/download/${tag}/oauth2-proxy-${tag}.windows-amd64.tar.gz",
                        },
                    },
                },
            },
        },
    },

    -- SHA256s are from the official per-archive -sha256sum.txt release assets.
    xpm = {
        linux = {
            source = "https://github.com/oauth2-proxy/oauth2-proxy/releases/download/v${version}/oauth2-proxy-v${version}.linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "7.15.6" },
            ["7.15.6"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "91b3e86d9c2de679a516e6696704e3fd1acf67e8b8f7be77b618f086f72fb1f0",
                    aarch64 = "3593e50daa517eaa8f8d0966b95786a61a4cdf491694dc9091b8cd32daa85d56",
                },
            },
        },
        macosx = {
            source = "https://github.com/oauth2-proxy/oauth2-proxy/releases/download/v${version}/oauth2-proxy-v${version}.darwin-${arch_alias}.tar.gz",
            ["latest"] = { ref = "7.15.6" },
            ["7.15.6"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "70bf22f69a4ac4febb308339eb5fe02ffca5bd663a99fcd5b803255451881b8b",
                    aarch64 = "e41acbcd4a3f6bc4b50a1b0d25ff3c63074675ee24e60c68cfede20805aa7f17",
                },
            },
        },
        windows = {
            source = "https://github.com/oauth2-proxy/oauth2-proxy/releases/download/v${version}/oauth2-proxy-v${version}.windows-${arch_alias}.tar.gz",
            ["latest"] = { ref = "7.15.6" },
            ["7.15.6"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "2939f7230b1cccf932ba15a4cdcf1dca328dfc6077d9a14a881317d87c5cf253",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

function installed()
    return payload.present({ "oauth2-proxy" })
        or payload.present({ "oauth2-proxy.exe" })
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local dirname = assert(archive:match("([^/]+)%.tar%.gz$"), "expected an oauth2-proxy tar.gz archive")
    local exe = dirname:find(".windows-", 1, true) and "oauth2-proxy.exe" or "oauth2-proxy"
    payload.unpack({ extracted = dirname })
    payload.require({ exe })
    return true
end

function config()
    xvm.add("oauth2-proxy", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("oauth2-proxy")
    return true
end
