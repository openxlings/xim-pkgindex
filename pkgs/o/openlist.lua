package = {
    spec = "2",
    name = "openlist",
    description = "Community-maintained file-list server with multiple storage backends",
    homepage = "https://oplist.org/",
    authors = {"OpenListTeam"},
    licenses = {"AGPL-3.0"},
    repo = "https://github.com/OpenListTeam/OpenList",
    docs = "https://doc.oplist.org/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"file-management", "network", "server"},
    keywords = {"openlist", "file-list", "webdav", "cloud-storage"},
    programs = {"openlist"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/OpenListTeam/OpenList/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/OpenListTeam/OpenList/releases/download/${tag}/openlist-linux-musl-amd64.tar.gz",
                        aarch64 = "https://github.com/OpenListTeam/OpenList/releases/download/${tag}/openlist-linux-musl-arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/OpenListTeam/OpenList/releases/download/${tag}/openlist-darwin-amd64.tar.gz",
                        aarch64 = "https://github.com/OpenListTeam/OpenList/releases/download/${tag}/openlist-darwin-arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/OpenListTeam/OpenList/releases/download/${tag}/openlist-windows-amd64.zip",
                        aarch64 = "https://github.com/OpenListTeam/OpenList/releases/download/${tag}/openlist-windows-arm64.zip",
                    },
                } },
            },
        },
    },

    -- Linux uses the upstream linux-musl binaries, documented for musl systems;
    -- this single-file build also runs on the tested glibc host. The GitHub
    -- release API supplies per-asset SHA256 digests; upstream sidecars are MD5.
    xpm = {
        linux = {
            source = "https://github.com/OpenListTeam/OpenList/releases/download/v${version}/openlist-linux-musl-${arch_alias}.tar.gz",
            ["latest"] = { ref = "4.2.10" },
            ["4.2.10"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "d862094de34f8cca4a57dcee8fb21e4f935fc4fcbd6a561b66ab2e07852e7e82",
                    aarch64 = "296f7ea4ccceb1f973b711937c3934e071705588596f4d070afd1a516dae4067",
                },
            },
        },
        macosx = {
            source = "https://github.com/OpenListTeam/OpenList/releases/download/v${version}/openlist-darwin-${arch_alias}.tar.gz",
            ["latest"] = { ref = "4.2.10" },
            ["4.2.10"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "5ec248be32c70ac6e5331b95ad8307827b63fb6a26742d22ce401b8093b491dd",
                    aarch64 = "160f22aba518107bc4523c4b1a27afb6af3b00aed9870ea37505ebca2d4b8ccc",
                },
            },
        },
        windows = {
            source = "https://github.com/OpenListTeam/OpenList/releases/download/v${version}/openlist-windows-${arch_alias}.zip",
            ["latest"] = { ref = "4.2.10" },
            ["4.2.10"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e5317fb186a541558421ffebd4b0b9579d0292f9e884025f0b85994bbf6c7c81",
                    aarch64 = "90a695c3e0b2d18bcae14beeda0828980d75419f7b0d2c0d89d03b5f8e1831e1",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function executable_name()
    local archive = tostring(pkginfo.install_file()):lower()
    return archive:match("%.zip$") and "openlist.exe" or "openlist"
end

function installed()
    local dir = pkginfo.install_dir()
    return os.isfile(dir .. "/openlist") or os.isfile(dir .. "/openlist.exe")
end

function install()
    local dir = pkginfo.install_dir()
    local archive = tostring(pkginfo.install_file()):lower()
    local exe = executable_name()

    if archive:match("%.zip$") then
        payload.unpack{}
    else
        os.tryrm(dir)
        assert(os.isfile(exe), "openlist: release archive is missing " .. exe)
        os.mkdir(dir)
        os.mv(exe, dir .. "/" .. exe)
        system.exec(string.format('chmod +x "%s"', dir .. "/" .. exe))
    end

    payload.require({exe})
    return true
end

function config()
    local dir = pkginfo.install_dir()
    local exe = executable_name()
    assert(os.isfile(dir .. "/" .. exe), "openlist: executable is missing from " .. dir)
    xvm.add("openlist", { bindir = dir })
    return true
end

function uninstall()
    xvm.remove("openlist")
    return true
end
