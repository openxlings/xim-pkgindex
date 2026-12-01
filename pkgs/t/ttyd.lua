-- ttyd: share a terminal over the web (tsl0922/ttyd).
--
-- Verified against the upstream 1.7.7 release and its SHA256SUMS manifest:
--   linux/x86_64: ttyd.x86_64  8a217c968aba172e0dbf3f34447218dc015bc4d5e59bf51db2f2cd12b7be4f55
--   linux/aarch64: ttyd.aarch64 b38acadd89d1d396a0f5649aa52c539edbad07f4bc7348b27b4f4b7219dd4165
-- Both assets are raw, stripped, statically linked ELF executables with no
-- PT_INTERP or DT_NEEDED entries. The Windows ttyd.win32.exe asset is not
-- included because this package's supported target is Linux x86_64/aarch64.
-- The release manifest is SHA256SUMS (not per-asset .sha256 sidecars); the
-- hashes above were also checked against fresh downloads before publication.
--
-- ttyd does not start a server during install or configuration. Users should
-- configure authentication/TLS as documented by upstream and use it only on
-- trusted networks when manually starting the service.

package = {
    spec = "2",

    name = "ttyd",
    description = "Share a terminal over the web",
    homepage = "https://tsl0922.github.io/ttyd/",
    authors = {"tsl0922"},
    maintainers = {"tsl0922"},
    licenses = {"MIT"},
    repo = "https://github.com/tsl0922/ttyd",
    docs = "https://github.com/tsl0922/ttyd#readme",


    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"terminal", "web", "server", "tools"},
    keywords = {"ttyd", "terminal", "web", "websocket", "terminal-sharing"},

    programs = {"ttyd"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/tsl0922/ttyd/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/tsl0922/ttyd/releases/download/${tag}/ttyd.x86_64",
                            aarch64 = "https://github.com/tsl0922/ttyd/releases/download/${tag}/ttyd.aarch64",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/ttyd
                GLOBAL = "https://github.com/tsl0922/ttyd/releases/download/${version}/ttyd.${arch}",
                CN = "https://gitcode.com/xlings-res/ttyd/releases/download/${version}/ttyd.${arch}",
            },
            ["latest"] = { ref = "1.7.7" },
            ["1.7.7"] = {
                sha256 = {
                    x86_64 = "8a217c968aba172e0dbf3f34447218dc015bc4d5e59bf51db2f2cd12b7be4f55",
                    aarch64 = "b38acadd89d1d396a0f5649aa52c539edbad07f4bc7348b27b4f4b7219dd4165",
                },
                revision = 1,
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")

local function binary_path()
    return pkginfo.install_dir() .. "/ttyd"
end

function installed()
    return os.isfile(binary_path())
end

function install()
    local src = tostring(pkginfo.install_file() or "")
    if src == "" or not os.isfile(src) then
        error("ttyd: downloaded raw binary is missing: " .. src)
    end

    local dir = pkginfo.install_dir()
    local target = dir .. "/ttyd"
    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(src, target)
    system.exec(string.format([[chmod +x "%s"]], target))

    if not os.isfile(target) then
        error("ttyd: executable missing after install at " .. target)
    end
    return true
end

function config()
    xvm.add("ttyd", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("ttyd")
    return true
end
