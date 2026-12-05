-- Official flat archives contain mailpit[.exe], LICENSE and README.md.
-- SHA256 values verified against GitHub release asset digests for v1.34.0.
-- Installs the executable only: no service registration or automatic startup.
package = {
    spec = "2",
    name = "mailpit",
    description = "Email testing tool with an SMTP capture server, web UI and API",
    homepage = "https://mailpit.axllent.org",
    repo = "https://github.com/axllent/mailpit",
    docs = "https://mailpit.axllent.org/docs/",
    authors = {"Ralph Slooten and contributors"},
    maintainers = {"axllent"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "development", "email"},
    keywords = {"mailpit", "smtp", "email", "testing"},
    programs = {"mailpit"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/axllent/mailpit/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/axllent/mailpit/releases/download/${tag}/mailpit-linux-amd64.tar.gz",
                        aarch64 = "https://github.com/axllent/mailpit/releases/download/${tag}/mailpit-linux-arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/axllent/mailpit/releases/download/${tag}/mailpit-darwin-amd64.tar.gz",
                        aarch64 = "https://github.com/axllent/mailpit/releases/download/${tag}/mailpit-darwin-arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/axllent/mailpit/releases/download/${tag}/mailpit-windows-amd64.zip",
                        aarch64 = "https://github.com/axllent/mailpit/releases/download/${tag}/mailpit-windows-arm64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/axllent/mailpit/releases/download/v${version}/mailpit-linux-${arch_alias}.tar.gz",
            latest = { ref = "1.34.1" },
            ["1.34.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "af236b42f171b1c74f0ac5ff444f44d36f2f2ecc0134f5a2f1d4e307e56a0d2c",
                    aarch64 = "179f3fe9642edb3a123edc613003e45641869c5b2728c2076c7bef1c3e09dd01",
                },
            },
            ["1.34.1"] = {
                x86_64 = {
                    url = "https://github.com/axllent/mailpit/releases/download/v1.34.1/mailpit-linux-amd64.tar.gz",
                    sha256 = "018fb5d931f8d3725ea46839622fcb89ab2440a104186c7f410a74ada04895cc",
                },
                aarch64 = {
                    url = "https://github.com/axllent/mailpit/releases/download/v1.34.1/mailpit-linux-arm64.tar.gz",
                    sha256 = "0561a0dd94fa42836854c10eaadce02d176e8ff0cbfb556243d92ccc5dbf473b",
                },
            },
        },
        macosx = {
            source = "https://github.com/axllent/mailpit/releases/download/v${version}/mailpit-darwin-${arch_alias}.tar.gz",
            latest = { ref = "1.34.1" },
            ["1.34.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "a497582d4e9f9a5d0eea84f8622530533dce0797cf8a4952bd7a59487e5d9c7c",
                    aarch64 = "32933e0bd17e9738f19ab2eb5ec4d50e183448c9f29ba97e762d418a0f72e854",
                },
            },
            ["1.34.1"] = {
                x86_64 = {
                    url = "https://github.com/axllent/mailpit/releases/download/v1.34.1/mailpit-darwin-amd64.tar.gz",
                    sha256 = "85521713bd38f73c6fce2ffdfd756df1644f6e6e294334aa944d485e76c45d56",
                },
                aarch64 = {
                    url = "https://github.com/axllent/mailpit/releases/download/v1.34.1/mailpit-darwin-arm64.tar.gz",
                    sha256 = "78d38a3a625d52133cc1542fda6f2936eae9e27b21996b89ca777a85d906144e",
                },
            },
        },
        windows = {
            source = "https://github.com/axllent/mailpit/releases/download/v${version}/mailpit-windows-${arch_alias}.zip",
            latest = { ref = "1.34.1" },
            ["1.34.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "8f080d41374bf22686606374a0a483c8563c1bf29ae078179792392ff8c911d7",
                    aarch64 = "59ccb08fb30660e9f0e3f8a721abc32a4aca88ba37cea004ec69940245d8554e",
                },
            },
            ["1.34.1"] = {
                x86_64 = {
                    url = "https://github.com/axllent/mailpit/releases/download/v1.34.1/mailpit-windows-amd64.zip",
                    sha256 = "6a562cb4d37d5806fa024e0614de7513e0b132934d47bd9b249bed1ff31eced3",
                },
                aarch64 = {
                    url = "https://github.com/axllent/mailpit/releases/download/v1.34.1/mailpit-windows-arm64.zip",
                    sha256 = "068687040bb9eb7deaf626406e73cec0ad139bd34079de10b5c8a7c2d737c822",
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
    return payload.present { "LICENSE", "README.md" }
        and (payload.present { "mailpit" } or payload.present { "mailpit.exe" })
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    local normalized = archive:gsub("\\", "/")
    local exe = normalized:match("%.zip$") and "mailpit.exe" or "mailpit"
    if exe == "mailpit.exe" then
        payload.unpack {}
    else
        local parent = normalized:match("^(.*)/[^/]+$") or "."
        os.tryrm(dir)
        fs.mkdir_p(dir)
        for _, file in ipairs({ exe, "LICENSE", "README.md" }) do
            if not os.isfile(parent .. "/" .. file) then
                error("mailpit: missing extracted file " .. parent .. "/" .. file)
            end
            os.mv(parent .. "/" .. file, dir .. "/" .. file)
        end
        system.exec(string.format('chmod +x "%s/mailpit"', dir))
    end
    return payload.require { exe, "LICENSE", "README.md" }
end

function config()
    xvm.add("mailpit", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("mailpit")
    return true
end
