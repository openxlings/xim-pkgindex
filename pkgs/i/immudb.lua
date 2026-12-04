-- Official releases are standalone immudb server binaries. Installing registers the
-- command only; it never starts a server or writes a database/configuration.
package = {
    spec = "2",
    name = "immudb",
    description = "Tamper-evident database server (server binary only; not started on install)",
    homepage = "https://immudb.io",
    authors = {"Codenotary"},
    maintainers = {"codenotary"},
    licenses = {"BSL-1.1"},
    repo = "https://github.com/codenotary/immudb",
    docs = "https://docs.immudb.io/",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"database", "server", "tools"},
    keywords = {"immudb", "database", "immutable", "tamper-evident"},
    programs = {"immudb"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/codenotary/immudb/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/codenotary/immudb/releases/download/${tag}/immudb-${tag}-linux-amd64",
                            aarch64 = "https://github.com/codenotary/immudb/releases/download/${tag}/immudb-${tag}-linux-arm64",
                        },
                        macosx = {
                            x86_64 = "https://github.com/codenotary/immudb/releases/download/${tag}/immudb-${tag}-darwin-amd64",
                            aarch64 = "https://github.com/codenotary/immudb/releases/download/${tag}/immudb-${tag}-darwin-arm64",
                        },
                        windows = {
                            x86_64 = "https://github.com/codenotary/immudb/releases/download/${tag}/immudb-${tag}-windows-amd64.exe",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/codenotary/immudb/releases/download/v${version}/immudb-v${version}-linux-${arch_alias}",
            ["latest"] = { ref = "1.12.1" },
            ["1.12.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "07eda183f0f2e2fd3abbda74e2d93e4298c120299671a67e215154e7db9ca9b1",
                    aarch64 = "c8af131192a68224a738d283a7f97373a80cdad786c006df6da867151e35e3c9",
                },
            },
        },
        macosx = {
            source = "https://github.com/codenotary/immudb/releases/download/v${version}/immudb-v${version}-darwin-${arch_alias}",
            ["latest"] = { ref = "1.12.1" },
            ["1.12.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "0ef7cc653e1cbab37c53030f5d98c8004044560ae7a60dac5fa45a8aaff82037",
                    aarch64 = "fa20b5c49436ebbd71b49825e2ee67a43d35fd60bf2c34289e236aeb2eda84f7",
                },
            },
        },
        windows = {
            source = "https://github.com/codenotary/immudb/releases/download/v${version}/immudb-v${version}-windows-${arch_alias}.exe",
            ["latest"] = { ref = "1.12.1" },
            ["1.12.1"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "89254d5e2b1c5686138837a03e6cdabfed04f28eb1dbdef34d4c8b0e2c7db20e",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.shell")

local function is_windows()
    if os.getenv("OS") == "Windows_NT" then return true end
    local dir = tostring(pkginfo.install_dir() or "")
    if dir:match("^[A-Za-z]:") or dir:find("\\", 1, true) then return true end
    local asset = tostring(pkginfo.install_file() or "")
    return asset:match("%.exe$") ~= nil
end

local function executable_name()
    return is_windows() and "immudb.exe" or "immudb"
end

function installed()
    return os.isfile(pkginfo.install_dir() .. "/" .. executable_name())
end

function install()
    local asset = tostring(pkginfo.install_file() or "")
    if asset == "" or not os.isfile(asset) then
        error("immudb: release binary is missing: " .. asset)
    end

    local dir = pkginfo.install_dir()
    local target = dir .. "/" .. executable_name()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(asset, target)
    if not is_windows() then
        shell.exec({"chmod", "+x", target})
    end
    if not os.isfile(target) then
        error("immudb: release binary missing after install at " .. target)
    end
    return true
end

function config()
    xvm.add("immudb", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("immudb")
    return true
end
