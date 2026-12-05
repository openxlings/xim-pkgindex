-- Upstream archives retain mediamtx.yml and LICENSE beside the executable.
-- Linux amd64/arm64 are static ELFs (no INTERP or dynamic section).
-- Windows amd64 imports only kernel32.dll; no app-local VC runtime is needed.
package = {
    spec = "2",
    name = "mediamtx",
    description = "Ready-to-use media server and proxy for publishing, reading and forwarding live streams",
    homepage = "https://mediamtx.org",
    repo = "https://github.com/bluenviron/mediamtx",
    docs = "https://mediamtx.org/docs/",
    authors = {"bluenviron"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "multimedia", "tools"},
    keywords = {"mediamtx", "rtsp", "rtmp", "webrtc", "streaming"},
    programs = {"mediamtx"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/bluenviron/mediamtx/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/bluenviron/mediamtx/releases/download/${tag}/mediamtx_${tag}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/bluenviron/mediamtx/releases/download/${tag}/mediamtx_${tag}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/bluenviron/mediamtx/releases/download/${tag}/mediamtx_${tag}_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/bluenviron/mediamtx/releases/download/${tag}/mediamtx_${tag}_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/bluenviron/mediamtx/releases/download/${tag}/mediamtx_${tag}_windows_amd64.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/bluenviron/mediamtx/releases/download/v${version}/mediamtx_v${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.22.1" },
            ["1.22.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "48a22c9e14fce39f7f4fe8082c4a6a02b3e323e245335e30d14bda0a96ed8174",
                    aarch64 = "3de0883559baaaecbe7054eda57821c5ebb4ed2e55eb938645a82d2b91c8f6ae",
                },
            },
            ["1.22.1"] = {
                x86_64 = {
                    url = "https://github.com/bluenviron/mediamtx/releases/download/v1.22.1/mediamtx_v1.22.1_linux_amd64.tar.gz",
                    sha256 = "654fefeaefacec7af6b439ab918cddef24189111a50a6df23ee29aa0c0c31d13",
                },
                aarch64 = {
                    url = "https://github.com/bluenviron/mediamtx/releases/download/v1.22.1/mediamtx_v1.22.1_linux_arm64.tar.gz",
                    sha256 = "8e87db9faa4f875a1edbae708cfc817ded30ea24a0a249a7f30ae46015d53bf7",
                },
            },
        },
        macosx = {
            source = "https://github.com/bluenviron/mediamtx/releases/download/v${version}/mediamtx_v${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.22.1" },
            ["1.22.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "fa183e2e5312d67c98710623c95e151fadcacafed6d6d3062c7a346549ffb04d",
                    aarch64 = "cdd8bcb12f2d7a6183dc961b1afdc4d8f5f85374e4a6f10407298372203353c4",
                },
            },
            ["1.22.1"] = {
                x86_64 = {
                    url = "https://github.com/bluenviron/mediamtx/releases/download/v1.22.1/mediamtx_v1.22.1_darwin_amd64.tar.gz",
                    sha256 = "f6b1df4e97b18c1e0ca1a76e4f687c2afcb78b4c49521680565b28262204ad51",
                },
                aarch64 = {
                    url = "https://github.com/bluenviron/mediamtx/releases/download/v1.22.1/mediamtx_v1.22.1_darwin_arm64.tar.gz",
                    sha256 = "eb73011e3fc8ad2e709bf962e7101417cfcf700d465125d55686bbe6a50e85ce",
                },
            },
        },
        windows = {
            source = "https://github.com/bluenviron/mediamtx/releases/download/v${version}/mediamtx_v${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "1.22.1" },
            ["1.22.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "31442c7b06f99a5c1804b3f06d1627583981b0489ed752bc29935635c80ed479",
                },
            },
            ["1.22.1"] = {
                x86_64 = {
                    url = "https://github.com/bluenviron/mediamtx/releases/download/v1.22.1/mediamtx_v1.22.1_windows_amd64.zip",
                    sha256 = "6e089bab90e6bc95ac1493665935c27c6f0c317df085785f14ed704c366b80a2",
                },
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
        or tostring(pkginfo.install_file() or ""):match("%.zip$") ~= nil
    return {windows and "mediamtx.exe" or "mediamtx", "mediamtx.yml", "LICENSE"}
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local files = required_files()
    if archive:match("%.zip$") then
        payload.unpack{}
    else
        -- The POSIX tarballs have no enclosing directory: xlings extracts
        -- their three entries directly beside the downloaded archive.
        local parent = archive:match("^(.*)/[^/]+$") or "."
        local dir = pkginfo.install_dir()
        os.tryrm(dir)
        fs.mkdir_p(dir)
        for _, name in ipairs(files) do
            os.mv(parent .. "/" .. name, dir .. "/" .. name)
        end
    end
    return payload.require(files)
end

function config()
    -- Register only the executable. The bundled configuration remains immutable
    -- package data; users explicitly choose their own config when starting it.
    xvm.add("mediamtx", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("mediamtx")
    return true
end
