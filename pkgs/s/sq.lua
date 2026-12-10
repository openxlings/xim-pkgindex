-- neilotoole/sq data wrangler, not the unrelated Sequoia OpenPGP command.
-- Official flat archives; both Linux builds are statically linked.
-- Windows upstream supports amd64 only and requires the OS Universal CRT.
-- Completions, manpages, and upstream skills stay in the payload, never in host config.
package = {
    spec = "2",
    name = "sq",
    description = "Query, join, and export structured data from databases, CSV, JSON, and Excel",
    homepage = "https://sq.io",
    authors = {"Neil O'Toole and contributors"},
    maintainers = {"neilotoole"},
    licenses = {"MIT"},
    repo = "https://github.com/neilotoole/sq",
    docs = "https://sq.io/docs/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "database"},
    keywords = {"sq", "sql", "csv", "json", "sqlite", "data"},
    programs = {"sq"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/neilotoole/sq/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/neilotoole/sq/releases/download/${tag}/sq-${version}-linux-amd64.tar.gz",
                        aarch64 = "https://github.com/neilotoole/sq/releases/download/${tag}/sq-${version}-linux-arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/neilotoole/sq/releases/download/${tag}/sq-${version}-macos-amd64.tar.gz",
                        aarch64 = "https://github.com/neilotoole/sq/releases/download/${tag}/sq-${version}-macos-arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/neilotoole/sq/releases/download/${tag}/sq-${version}-windows-amd64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/neilotoole/sq/releases/download/v${version}/sq-${version}-linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.56.0" },
            ["0.55.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "38d6bb91c0fafd15f99f4d84f5792804d5b44041696f929bdee1bd5ed76e4a28",
                    aarch64 = "3a99e6b1ac6f2802ce620de453259b5fc9946f52c4b8ae13e93e0c9f2722dfcc",
                },
            },
            ["0.56.0"] = {
                arch_alias = {
                    x86_64 = "amd64",
                    aarch64 = "arm64",
                },
                sha256 = {
                    x86_64 = "d0fce0a2de2148bed16d9b82cb23b100ed6d36fb8ccb2d46629d9b8889df31b8",
                    aarch64 = "144207822ab59383d084319597e52daef7e7bf232ef6c624b4b25b068fefafcf",
                },
            },
        },
        macosx = {
            source = "https://github.com/neilotoole/sq/releases/download/v${version}/sq-${version}-macos-${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.56.0" },
            ["0.55.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "05aedd7ec6f321fc62945ba7fde83ae068f9af605813c871cb496b282660b383",
                    aarch64 = "2fefea08a0005146cf85ed59c6625a9561b4ad85b25e06d6c63fbd2be1137e41",
                },
            },
            ["0.56.0"] = {
                arch_alias = {
                    x86_64 = "amd64",
                    aarch64 = "arm64",
                },
                sha256 = {
                    x86_64 = "acbe7107167c94cc4a4a64dc2de8817cb808f5e2e81c65e486c2dea3b750c868",
                    aarch64 = "6404f145f71c06bf00cb861b82ab66c5ec6b1a4cf26631460c8caa0bda7717ee",
                },
            },
        },
        windows = {
            source = "https://github.com/neilotoole/sq/releases/download/v${version}/sq-${version}-windows-${arch_alias}.zip",
            ["latest"] = { ref = "0.56.0" },
            ["0.55.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "306e386aad133151ea6b3c8472673bcab69f008fd8a3d0d528353210a47f6de1",
                },
            },
            ["0.56.0"] = {
                arch_alias = {
                    x86_64 = "amd64",
                },
                sha256 = {
                    x86_64 = "344250d6224d72599b3a8cd3c25c04136822ba5ea2bf1f9608525f03ee9f07db",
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
    return {
        exe, "LICENSE", "README.md", "CHANGELOG.md",
        "completions/sq.bash", "completions/sq.fish", "completions/sq.zsh",
        "completions/sq.powershell", "manpages/sq.1.gz", "skills/sq/SKILL.md",
    }
end

function installed()
    -- Never run a bare sq: the host may provide Sequoia's unrelated binary.
    return payload.present(required_files("sq"))
        or payload.present(required_files("sq.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    if archive:match("%.zip$") then
        payload.unpack{}
        payload.require(required_files("sq.exe"))
    else
        local parent = archive:match("^(.*)/[^/]+$") or "."
        local dir = pkginfo.install_dir()
        fs.mkdir_p(dir)
        for _, file in ipairs({"sq", "LICENSE", "README.md", "CHANGELOG.md", "completions", "manpages", "skills"}) do
            os.mv(parent .. "/" .. file, dir .. "/" .. file)
        end
        payload.require(required_files("sq"))
    end
    return true
end

function config()
    xvm.add("sq", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("sq")
    return true
end
