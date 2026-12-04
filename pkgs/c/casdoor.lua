-- Install the complete, unmodified official distribution, including both licenses,
-- conf/app.conf and web/build. Community code is Apache-2.0; the bundled EE code
-- is subject to ee/LICENSE (not an Apache-2.0 grant for enterprise features).
--
-- Runtime model: invoke casdoor from a caller-owned instance directory containing
-- conf/app.conf, or pass -config /path/to/app.conf. Copy the shipped sample and
-- configure a database before starting it; upstream's sample targets local MySQL.
-- Logs, uploaded files, SQLite databases and sessions belong to that instance,
-- never the immutable package directory. frontendBaseDir locates the bundled UI
-- without changing cwd. Installation does not initialize or start any service.
package = {
    spec = "2",
    name = "casdoor",
    description = "Identity and access management server with a bundled web frontend",
    homepage = "https://casdoor.org",
    repo = "https://github.com/casdoor/casdoor",
    docs = "https://casdoor.org/docs/basic/server-installation",
    licenses = {"Apache-2.0", "LicenseRef-Casdoor-Enterprise"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "security"},
    keywords = {"casdoor", "identity", "authentication", "oauth", "oidc", "sso"},
    programs = {"casdoor"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/casdoor/casdoor/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/casdoor/casdoor/releases/download/${tag}/casdoor_Linux_x86_64.tar.gz",
                        aarch64 = "https://github.com/casdoor/casdoor/releases/download/${tag}/casdoor_Linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/casdoor/casdoor/releases/download/${tag}/casdoor_Darwin_x86_64.tar.gz",
                        aarch64 = "https://github.com/casdoor/casdoor/releases/download/${tag}/casdoor_Darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/casdoor/casdoor/releases/download/${tag}/casdoor_Windows_x86_64.zip",
                        aarch64 = "https://github.com/casdoor/casdoor/releases/download/${tag}/casdoor_Windows_arm64.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/casdoor/casdoor/releases/download/v${version}/casdoor_Linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "4.33.0" },
            ["4.33.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "c3076bb4afd8be3bd9341210590f16b9b258e6b751a3aa300679e35260f98ada",
                    aarch64 = "86256fb7d6427e0a86aa0e67f091a9a3419337de4affba9e263e7ac25badf01f",
                },
            },
        },
        macosx = {
            source = "https://github.com/casdoor/casdoor/releases/download/v${version}/casdoor_Darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "4.33.0" },
            ["4.33.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e6e5363546b591985efaf2e0ee8e46ca9a6f794fca11ae0ba59103a705f53622",
                    aarch64 = "a69c80ee8977cb256761cebb09f76fe112c90adfe7bafd942b99422aa9072fa7",
                },
            },
        },
        windows = {
            source = "https://github.com/casdoor/casdoor/releases/download/v${version}/casdoor_Windows_${arch_alias}.zip",
            ["latest"] = { ref = "4.33.0" },
            ["4.33.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "cf2e159dadd72552447252a9cffd6e487c3804bbba70d6e631b0e02c3750ef11",
                    aarch64 = "1dab854ad385608fe4ac7819bc2e72436dd6445bbb56305be076e50f1f5059a3",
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

local function required_files()
    local windows = tostring(pkginfo.install_file()):lower():match("%.zip$")
        or os.getenv("OS") == "Windows_NT"
    return { windows and "casdoor.exe" or "casdoor", "LICENSE", "ee/LICENSE",
             "conf/app.conf", "web/build/index.html" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local files = required_files()
    if files[1] == "casdoor.exe" then
        payload.unpack{}
    else
        local dir = pkginfo.install_dir()
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({"tar", "-xzf", pkginfo.install_file(), "-C", dir})
        shell.exec({"chmod", "+x", dir .. "/casdoor"})
    end
    return payload.require(files)
end

function config()
    xvm.add("casdoor", {
        bindir = pkginfo.install_dir(),
        envs = { frontendBaseDir = pkginfo.install_dir() .. "/web/build" },
    })
    return true
end

function uninstall()
    xvm.remove("casdoor")
    return true
end
