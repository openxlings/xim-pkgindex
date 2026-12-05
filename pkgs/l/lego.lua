-- Official flat archives contain lego[.exe], LICENSE and CHANGELOG.md.
-- Both Linux binaries are static Go executables. macOS links only system
-- libraries/frameworks; Windows imports only kernel32.dll (no extra runtime).
-- Installing only unpacks/registers the client: no services, credentials,
-- account registration, certificate requests or user configuration changes.
package = {
    spec = "2",
    name = "lego",
    description = "Let's Encrypt and ACME client and library written in Go",
    homepage = "https://go-acme.github.io/lego/",
    authors = {"go-acme contributors"},
    maintainers = {"go-acme"},
    licenses = {"MIT"},
    repo = "https://github.com/go-acme/lego",
    docs = "https://go-acme.github.io/lego/usage/cli/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "security", "tools"},
    keywords = {"lego", "acme", "letsencrypt", "tls", "certificates", "dns"},
    programs = {"lego"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/go-acme/lego/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/go-acme/lego/releases/download/${tag}/lego_${tag}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/go-acme/lego/releases/download/${tag}/lego_${tag}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/go-acme/lego/releases/download/${tag}/lego_${tag}_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/go-acme/lego/releases/download/${tag}/lego_${tag}_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/go-acme/lego/releases/download/${tag}/lego_${tag}_windows_amd64.zip",
                        aarch64 = "https://github.com/go-acme/lego/releases/download/${tag}/lego_${tag}_windows_arm64.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/lego
                GLOBAL = "https://github.com/go-acme/lego/releases/download/v${version}/lego_v${version}_linux_${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/lego/releases/download/${version}/lego_v${version}_linux_${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "5.8.2" },
            ["5.8.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "0f0c1448b100e240772077bb426d268120eaf68082744349b65c9aae1bb4f005",
                    aarch64 = "91a5cd3c5cd12d33877d72d8ae58194446bc658371263eac07180667b3793f7a",
                },
                revision = 1,
            },
            ["5.8.2"] = {
                x86_64 = {
                    url = "https://github.com/go-acme/lego/releases/download/v5.8.2/lego_v5.8.2_linux_amd64.tar.gz",
                    sha256 = "01ed18fc73c85dba576ebeba4d29e685be975dbacb305831dd353c9f8b6f6907",
                },
                aarch64 = {
                    url = "https://github.com/go-acme/lego/releases/download/v5.8.2/lego_v5.8.2_linux_arm64.tar.gz",
                    sha256 = "02d61ed21d6361353425fec36305c354cd7666c40079a240f54bcf056dd0bb4b",
                },
            },
        },
        macosx = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/lego
                GLOBAL = "https://github.com/go-acme/lego/releases/download/v${version}/lego_v${version}_darwin_${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/lego/releases/download/${version}/lego_v${version}_darwin_${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "5.8.2" },
            ["5.8.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "09f4cfba9b5362cda85b7fd807feb4474329d578ddc0bd067d7079647fdbc23d",
                    aarch64 = "802cbca381566d4dc5e79f7cc9130f2a02648a4bcc602e43c5bf5445000eb402",
                },
                revision = 1,
            },
            ["5.8.2"] = {
                x86_64 = {
                    url = "https://github.com/go-acme/lego/releases/download/v5.8.2/lego_v5.8.2_darwin_amd64.tar.gz",
                    sha256 = "4068a62fed15af87ebd17f03f07f9a99d1b6e881707df46c966bd2c22d660156",
                },
                aarch64 = {
                    url = "https://github.com/go-acme/lego/releases/download/v5.8.2/lego_v5.8.2_darwin_arm64.tar.gz",
                    sha256 = "96f7a10b82b0de96af10377149faa40e00bdd3271df23391b6b3aba32f2ea3d4",
                },
            },
        },
        windows = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/lego
                GLOBAL = "https://github.com/go-acme/lego/releases/download/v${version}/lego_v${version}_windows_${arch_alias}.zip",
                CN = "https://gitcode.com/xlings-res/lego/releases/download/${version}/lego_v${version}_windows_${arch_alias}.zip",
            },
            ["latest"] = { ref = "5.8.2" },
            ["5.8.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "ef8bd824598939084c218560f560987d358f4a60512c301f3410f8b260ca3667",
                    aarch64 = "f2402ba58d6ee995bb02932002006aa3cd52f95002fa2ec8f0767959129de672",
                },
                revision = 1,
            },
            ["5.8.2"] = {
                x86_64 = {
                    url = "https://github.com/go-acme/lego/releases/download/v5.8.2/lego_v5.8.2_windows_amd64.zip",
                    sha256 = "56034ce9625107393068ccc738900fd6fe82b253ca468410d5a161681f121938",
                },
                aarch64 = {
                    url = "https://github.com/go-acme/lego/releases/download/v5.8.2/lego_v5.8.2_windows_arm64.zip",
                    sha256 = "0b7f364677596b0267b04ff1fcb3a0b88e0322e3169d6b48fc367bd847fbc1bd",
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

local function required_files(exe)
    return { exe, "LICENSE", "CHANGELOG.md" }
end

function installed()
    return payload.present(required_files("lego"))
        or payload.present(required_files("lego.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file() or ""):gsub("\\", "/")
    local dir = pkginfo.install_dir()
    local is_win = archive:match("%.zip$") ~= nil
    if is_win then
        payload.unpack{}
    else
        if archive == "" or not os.isfile(archive) then
            error("lego: archive not found: " .. archive)
        end
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({ "tar", "-xzf", archive, "-C", dir })
    end
    payload.require(required_files(is_win and "lego.exe" or "lego"))
    return true
end

function config()
    xvm.add("lego", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("lego")
    return true
end
