-- Official standalone CLI archives, verified against v3.21.0/checksums.txt.
-- Linux binaries are static; Windows imports only kernel32.dll.
-- Upstream publishes no Windows ARM64 CLI archive. No agent/server is installed.
package = {
    spec = "2",
    name = "woodpecker-cli",
    description = "Woodpecker CI command-line client and offline pipeline linter",
    homepage = "https://woodpecker-ci.org",
    repo = "https://github.com/woodpecker-ci/woodpecker",
    docs = "https://woodpecker-ci.org/docs/cli",
    maintainers = {"woodpecker-ci"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "cli", "ci"},
    keywords = {"woodpecker", "ci", "pipeline", "lint"},
    programs = {"woodpecker-cli"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/woodpecker-ci/woodpecker/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/woodpecker-ci/woodpecker/releases/download/${tag}/woodpecker-cli_linux_amd64.tar.gz",
                            aarch64 = "https://github.com/woodpecker-ci/woodpecker/releases/download/${tag}/woodpecker-cli_linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/woodpecker-ci/woodpecker/releases/download/${tag}/woodpecker-cli_darwin_amd64.tar.gz",
                            aarch64 = "https://github.com/woodpecker-ci/woodpecker/releases/download/${tag}/woodpecker-cli_darwin_arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/woodpecker-ci/woodpecker/releases/download/${tag}/woodpecker-cli_windows_amd64.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/woodpecker-cli
                GLOBAL = "https://github.com/woodpecker-ci/woodpecker/releases/download/v${version}/woodpecker-cli_linux_${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/woodpecker-cli/releases/download/${version}/woodpecker-cli_linux_${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "3.21.0" },
            ["3.21.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "47b14c4fe14ade8555519c7b4b8948922d89e4baeb7b23ae7c504e520094f239",
                    aarch64 = "7f44010b207c0c7154c00041cf0a0ae6fc35941fa0a5193e4934b7d3b795df2d",
                },
                revision = 1,
            },
        },
        macosx = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/woodpecker-cli
                GLOBAL = "https://github.com/woodpecker-ci/woodpecker/releases/download/v${version}/woodpecker-cli_darwin_${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/woodpecker-cli/releases/download/${version}/woodpecker-cli_darwin_${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "3.21.0" },
            ["3.21.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "c522371c360d891d433882071428ef92ef2c476c877d3111368319d0e9098312",
                    aarch64 = "a91871cfc64d621123f7c4126419e8eef26cad1fb5d4b343d02b801ef22b270a",
                },
                revision = 1,
            },
        },
        windows = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/woodpecker-cli
                GLOBAL = "https://github.com/woodpecker-ci/woodpecker/releases/download/v${version}/woodpecker-cli_windows_${arch_alias}.zip",
                CN = "https://gitcode.com/xlings-res/woodpecker-cli/releases/download/${version}/woodpecker-cli_windows_${arch_alias}.zip",
            },
            ["latest"] = { ref = "3.21.0" },
            ["3.21.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "a5db3caf796c2a9e9f7f40acc94e2f8697f2aae75019e7a28b6de777a18bca6d",
                },
                revision = 1,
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
    return payload.present{"woodpecker-cli"}
        or payload.present{"woodpecker-cli.exe"}
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local dir = pkginfo.install_dir()
    if archive:match("%.zip$") then
        payload.unpack()
        payload.require{"woodpecker-cli.exe"}
    else
        local parent = archive:match("^(.*)/[^/]+$") or "."
        local binary = parent .. "/woodpecker-cli"
        assert(os.isfile(binary), "woodpecker-cli: extracted binary missing from " .. parent)
        os.tryrm(dir)
        fs.mkdir_p(dir)
        os.mv(binary, dir .. "/woodpecker-cli")
        shell.exec({"chmod", "+x", dir .. "/woodpecker-cli"})
        payload.require{"woodpecker-cli"}
    end
    return true
end

function config()
    xvm.add("woodpecker-cli", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("woodpecker-cli")
    return true
end
