-- Official binaries from xxxserxxx's maintained fork, not cjbassi's archived original.
-- Upstream's Windows binaries are provided with limited testing; no arm64 asset exists.
package = {
    spec = "2",
    name = "gotop",
    description = "Terminal-based graphical activity monitor (xxxserxxx fork)",
    homepage = "https://github.com/xxxserxxx/gotop",
    repo = "https://github.com/xxxserxxx/gotop",
    docs = "https://github.com/xxxserxxx/gotop#readme",
    maintainers = {"xxxserxxx"},
    licenses = {"MIT-Festival"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "system", "cli"},
    keywords = {"gotop", "monitor", "cpu", "memory", "tui"},
    programs = {"gotop"},
    xvm_enable = true,
    xpm = {
        linux = {
            ["latest"] = { ref = "4.2.0" },
            ["4.2.0"] = {
                x86_64 = {
                    url = "https://github.com/xxxserxxx/gotop/releases/download/v4.2.0/gotop_v4.2.0_linux_amd64.tgz",
                    sha256 = "7dbf3619f07b82a8a6145dce7ad8149067550dd950e4f2ca54208b45380394b7",
                },
                aarch64 = {
                    url = "https://github.com/xxxserxxx/gotop/releases/download/v4.2.0/gotop_v4.2.0_linux_arm64.tgz",
                    sha256 = "eda4be392d641c5a654adbe2606c8a2a045117ea6a6dd1a5f4454c3326fc5987",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "4.2.0" },
            ["4.2.0"] = {
                x86_64 = {
                    url = "https://github.com/xxxserxxx/gotop/releases/download/v4.2.0/gotop_v4.2.0_darwin_amd64.tgz",
                    sha256 = "beed559158bd8ade7914b142735e2a9fb061889a7fcb0054a28c20834ba0bbe5",
                },
                aarch64 = {
                    url = "https://github.com/xxxserxxx/gotop/releases/download/v4.2.0/gotop_v4.2.0_darwin_arm64.tgz",
                    sha256 = "e86296a833d4673a92945a38327b8b2e77d757d059a5dd491cd5ee4569110439",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "4.2.0" },
            ["4.2.0"] = {
                x86_64 = {
                    url = "https://github.com/xxxserxxx/gotop/releases/download/v4.2.0/gotop_v4.2.0_windows_amd64.zip",
                    sha256 = "2d8a1462aeead9a8a05a76948b8b0085e7d1f133cd2e44fd63dc188d3b4b3c70",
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

function installed()
    return payload.present({ "gotop" }) or payload.present({ "gotop.exe" })
end

function install()
    local archive = tostring(pkginfo.install_file())
    local windows = archive:match("%.zip$") ~= nil
    local dir = pkginfo.install_dir()
    if windows then
        payload.unpack{}
    else
        -- All upstream tarballs contain a single executable at archive root.
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({ "tar", "-xzf", archive, "-C", dir })
        shell.exec({ "chmod", "+x", dir .. "/gotop" })
    end
    payload.require({ windows and "gotop.exe" or "gotop" })
    return true
end

function config()
    xvm.add("gotop", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("gotop")
    return true
end
