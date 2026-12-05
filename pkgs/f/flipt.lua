-- Official archives contain flipt and LICENSE at their root; retain both.
-- Both Linux ELFs have no interpreter or dynamic section. macOS imports only
-- system libraries/frameworks. No bundled native libraries or external UI
-- assets are present, and no additional runtime package is required.
-- Upstream publishes no Windows binary. FCL-1.0-MIT is source-available,
-- not an OSI-approved license; retain its redistribution/use restrictions.
package = {
    spec = "2",
    name = "flipt",
    description = "Git-native feature management server and feature-flag validation CLI",
    homepage = "https://flipt.io",
    repo = "https://github.com/flipt-io/flipt",
    docs = "https://docs.flipt.io",
    maintainers = { "https://github.com/flipt-io/flipt/graphs/contributors" },
    licenses = { "FCL-1.0-MIT" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "development" },
    keywords = { "flipt", "feature-flags", "feature-management", "git" },
    programs = { "flipt" },
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/flipt-io/flipt/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/flipt-io/flipt/releases/download/${tag}/flipt_linux_x86_64.tar.gz",
                            aarch64 = "https://github.com/flipt-io/flipt/releases/download/${tag}/flipt_linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/flipt-io/flipt/releases/download/${tag}/flipt_darwin_x86_64.tar.gz",
                            aarch64 = "https://github.com/flipt-io/flipt/releases/download/${tag}/flipt_darwin_arm64.tar.gz",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/flipt-io/flipt/releases/download/v${version}/flipt_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.14.2" },
            ["2.14.2"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "5fd81c3b3139cb1865bb901e7d3613bedb5c4cb2a3fdc7183d3e8e3f0a06e5da",
                    aarch64 = "fd429f424eb223012794ad8503183b3d328bd165a77991f8779073ccf85e38aa",
                },
            },
        },
        macosx = {
            source = "https://github.com/flipt-io/flipt/releases/download/v${version}/flipt_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.14.2" },
            ["2.14.2"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "4784e7f80c3bf860212ea101b35aaef71a87941a9ebd3a0aae7fedb86cdae0cb",
                    aarch64 = "19cb8a61139398220279da9bb987693f9af282755061e5c8df2831112157b0c3",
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

local required_files = { "flipt", "LICENSE" }

function installed()
    return payload.present(required_files)
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if not os.isfile(archive) then error("flipt: archive not found: " .. archive) end
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    shell.exec({ "tar", "-xzf", archive, "-C", dir })
    shell.exec({ "chmod", "+x", dir .. "/flipt" })
    payload.require(required_files)
    return true
end

function config()
    xvm.add("flipt", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("flipt")
    return true
end
