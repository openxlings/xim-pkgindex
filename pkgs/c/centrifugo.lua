package = {
    spec = "2",
    name = "centrifugo",
    description = "Scalable real-time messaging server",
    homepage = "https://centrifugal.dev/",
    repo = "https://github.com/centrifugal/centrifugo",
    docs = "https://centrifugal.dev/docs/getting-started/introduction",
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "server"},
    keywords = {"websocket", "realtime", "pubsub"},
    programs = {"centrifugo"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/centrifugal/centrifugo/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/centrifugal/centrifugo/releases/download/${tag}/centrifugo_${version}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/centrifugal/centrifugo/releases/download/${tag}/centrifugo_${version}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/centrifugal/centrifugo/releases/download/${tag}/centrifugo_${version}_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/centrifugal/centrifugo/releases/download/${tag}/centrifugo_${version}_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/centrifugal/centrifugo/releases/download/${tag}/centrifugo_${version}_windows_amd64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        source = "https://github.com/centrifugal/centrifugo/releases/download/v${version}/centrifugo_${version}_${os}_${arch_alias}.${ext}",
        linux = {
            ["latest"] = { ref = "6.10.4" },
            ["6.10.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "99cbf3107d6288726802936d13c7f4aa348a70456fcd3c9223d75c5bffe39d47",
                    aarch64 = "4c78ccb5e099b8725ccb456539917056f1abc77c399bc29b8b1ddcabe5c3ecd0",
                },
            },
        },
        macosx = {
            source = "https://github.com/centrifugal/centrifugo/releases/download/v${version}/centrifugo_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "6.10.4" },
            ["6.10.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e6007662a81f0db3a9db41884778a5830589e515e8e4c986f15638f78a48cbc2",
                    aarch64 = "bd107e221db2d8a9797d4f91e1d426105d2143b1d54ede27c55c3951322c76a4",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "6.10.4" },
            ["6.10.4"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = { x86_64 = "769b7e00c9547c9cce0e6c05d8f9a8f878af5c58a9b992587ada134521d04dcb" },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    local windows = os.getenv("OS") == "Windows_NT"
    return {windows and "centrifugo.exe" or "centrifugo", "LICENSE", "README.md", "CHANGELOG.md"}
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file())
    local files = required_files()
    if archive:match("%.zip$") then
        payload.unpack{}
    else
        local parent = archive:gsub("\\", "/"):match("^(.*)/[^/]+$") or "."
        os.tryrm(pkginfo.install_dir())
        fs.mkdir_p(pkginfo.install_dir())
        for _, name in ipairs(files) do
            os.mv(parent .. "/" .. name, pkginfo.install_dir() .. "/" .. name)
        end
    end
    payload.require(files)
    return true
end

function config()
    xvm.add("centrifugo", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("centrifugo")
    return true
end
