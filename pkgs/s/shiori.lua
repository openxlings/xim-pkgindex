-- Official v1.8.0 archives contain LICENSE, README.md and shiori[.exe]
-- at the archive root. SHA256 values are from upstream checksums.txt.
-- Upstream builds with CGO_ENABLED=0; SQLite works without a system library.

package = {
    spec = "2",
    name = "shiori",
    description = "A simple bookmark manager with a command-line and web interface",
    homepage = "https://github.com/go-shiori/shiori",
    authors = {"go-shiori"},
    licenses = {"MIT"},
    repo = "https://github.com/go-shiori/shiori",
    docs = "https://github.com/go-shiori/shiori/tree/master/docs",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "tools"},
    keywords = {"bookmarks", "sqlite", "self-hosted"},
    programs = {"shiori"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/go-shiori/shiori/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/go-shiori/shiori/releases/download/${tag}/shiori_Linux_x86_64_${version}.tar.gz",
                            aarch64 = "https://github.com/go-shiori/shiori/releases/download/${tag}/shiori_Linux_aarch64_${version}.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/go-shiori/shiori/releases/download/${tag}/shiori_Darwin_x86_64_${version}.tar.gz",
                            aarch64 = "https://github.com/go-shiori/shiori/releases/download/${tag}/shiori_Darwin_aarch64_${version}.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/go-shiori/shiori/releases/download/${tag}/shiori_Windows_x86_64_${version}.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/go-shiori/shiori/releases/download/v${version}/shiori_Linux_${arch}_${version}.tar.gz",
            ["latest"] = { ref = "1.8.0" },
            ["1.8.0"] = {
                sha256 = {
                    x86_64 = "20552c4d91c720dc9786d73a7f5b68abd9ed32addb177861f89ea5d4e5937d3f",
                    aarch64 = "ebfb94cc5ab955f379ec3af0b7194191f3989096ad37e7cb59e9ef3c12528fba",
                },
            },
        },
        macosx = {
            source = "https://github.com/go-shiori/shiori/releases/download/v${version}/shiori_Darwin_${arch}_${version}.tar.gz",
            ["latest"] = { ref = "1.8.0" },
            ["1.8.0"] = {
                sha256 = {
                    x86_64 = "d0a8f9fa2e3cc732fd1a21de661be62d3cd8ebbed74f4419153cf0e9f269be23",
                    aarch64 = "5c4acf285902ce96eb35f2b20877fde9692c26ebf47c1b7719faf19864362a63",
                },
            },
        },
        windows = {
            source = "https://github.com/go-shiori/shiori/releases/download/v${version}/shiori_Windows_${arch}_${version}.zip",
            ["latest"] = { ref = "1.8.0" },
            ["1.8.0"] = {
                sha256 = {
                    x86_64 = "f980aad5fde0571476babbca6563eed7d057b4f34b4b86d1adc3b756fa3572ef",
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

local function required_files()
    local bin = os.getenv("OS") == "Windows_NT" and "shiori.exe" or "shiori"
    return {bin, "LICENSE", "README.md"}
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    if archive:match("%.zip$") then
        payload.unpack{}
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        system.exec(string.format('tar -xf "%s" -C "%s"', archive, dir))
        system.exec(string.format('chmod +x "%s/shiori"', dir))
    end
    payload.require(required_files())
    return true
end

function config()
    xvm.add("shiori", {bindir = pkginfo.install_dir()})
    return true
end

function uninstall()
    xvm.remove("shiori")
    return true
end
