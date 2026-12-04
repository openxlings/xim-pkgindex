-- Upstream release archives are flat, checksum-verified tarballs. macOS assets exist,
-- but xim:git currently has no macOS provider, so only supported Git dependency
-- platforms are declared here.
package = {
    spec = "2",
    name = "bit",
    description = "A modernized Git CLI with command suggestions and workflow shortcuts",
    homepage = "https://github.com/chriswalz/bit",
    authors = {"Chris Walz"},
    licenses = {"MIT"},
    repo = "https://github.com/chriswalz/bit",
    docs = "https://github.com/chriswalz/bit#readme",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"git", "tools"},
    keywords = {"bit", "git", "cli", "workflow"},
    programs = {"bit"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/chriswalz/bit/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/chriswalz/bit/releases/download/${tag}/bit_${version}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/chriswalz/bit/releases/download/${tag}/bit_${version}_linux_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/chriswalz/bit/releases/download/${tag}/bit_${version}_windows_amd64.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            deps = { runtime = {"xim:git"} },
            ["latest"] = { ref = "1.1.2" },
            ["1.1.2"] = {
                x86_64 = {
                    url = "https://github.com/chriswalz/bit/releases/download/v1.1.2/bit_1.1.2_linux_amd64.tar.gz",
                    sha256 = "91ddf917eef0b76ddcbba6d95193479807df093d8b731c0f96dff29974acf2d5",
                },
                aarch64 = {
                    url = "https://github.com/chriswalz/bit/releases/download/v1.1.2/bit_1.1.2_linux_arm64.tar.gz",
                    sha256 = "464bf310947d39d873d13ef9506af9a7e358f41d25aacb6778e999505060c568",
                },
            },
        },
        windows = {
            deps = { runtime = {"xim:git"} },
            ["latest"] = { ref = "1.1.2" },
            ["1.1.2"] = {
                x86_64 = {
                    url = "https://github.com/chriswalz/bit/releases/download/v1.1.2/bit_1.1.2_windows_amd64.tar.gz",
                    sha256 = "d9203188a9564c04c1cfc4f2985ca36124bcf2f4ab993a93fe05d6ee96e948f4f",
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
import("xim.pkgindex.shell")

local function executable()
    local archive = tostring(pkginfo.install_file() or ""):gsub("\\", "/")
    return archive:find("_windows_", 1, true) and "bit.exe" or "bit"
end

local function required_files()
    return {executable(), "LICENSE", "README.md"}
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file() or ""):gsub("\\", "/")
    local parent = archive:match("^(.*)/[^/]+$") or "."
    local files = required_files()
    local dir = pkginfo.install_dir()

    -- xlings extracts tarballs beside the archive; these upstream archives
    -- have no enclosing directory, so move their actual payload files.
    if not os.isfile(parent .. "/" .. files[1]) then
        error("bit: extracted binary is missing beside " .. archive)
    end
    os.tryrm(dir)
    fs.mkdir_p(dir)
    for _, name in ipairs(files) do
        local source = parent .. "/" .. name
        if os.isfile(source) then
            os.mv(source, dir .. "/" .. name)
        end
    end
    if files[1] == "bit" then
        system.exec("chmod +x " .. shell.quote(dir .. "/bit"))
    end
    return payload.require(files)
end

function config()
    xvm.add("bit", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("bit")
    return true
end
