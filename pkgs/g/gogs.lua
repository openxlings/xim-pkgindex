package = {
    spec = "2",
    name = "gogs",
    description = "A painless self-hosted Git service",
    homepage = "https://gogs.io",
    repo = "https://github.com/gogs/gogs",
    docs = "https://gogs.io/docs",
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"server", "git", "tools"},
    keywords = {"gogs", "git", "self-hosted", "code-hosting"},
    programs = {"gogs"},
    xvm_enable = true,

    -- Upstream v0.14.4 Linux tarballs; URLs and SHA256 values are verified
    -- against the official release assets. The archive includes gogs/.
    xpm = {
        linux = {
            ["latest"] = { ref = "0.14.4" },
            ["0.14.4"] = {
                x86_64 = {
                    url = "https://github.com/gogs/gogs/releases/download/v0.14.4/gogs_v0.14.4_linux_amd64.tar.gz",
                    sha256 = "9ee864cb64688daf3b73cb1ea4b8e871ecf55b0630a50e12918de5ac19b258d0",
                },
                aarch64 = {
                    url = "https://github.com/gogs/gogs/releases/download/v0.14.4/gogs_v0.14.4_linux_arm64.tar.gz",
                    sha256 = "4037dc2173ca3a3bfa69caf6390264822dc5a58fda8688911b937e90d08afbe8",
                },
            },
        },
    },
}

import("xim.pkgindex.payload")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")

-- The official tarballs contain the full runtime tree under gogs/, including
-- the gogs executable and static assets; preserve that layout for runtime use.
local required_files = {"gogs"}

function install()
    local ok = payload.unpack{ extracted = "gogs" }
    if not ok then
        error("gogs release archive did not contain the expected gogs/ directory")
    end
    return payload.require(required_files)
end

function installed()
    return payload.present(required_files)
end

function config()
    xvm.add("gogs", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("gogs")
    return true
end
