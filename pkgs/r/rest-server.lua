-- Upstream's CGO-free Go binaries need no bundled runtime or restic client.
-- Install the portable archive only: no daemon, repository, credentials or ports
-- are configured. The bundled BSD-2-Clause notice is retained for redistribution.
package = {
    spec = "2",
    name = "rest-server",
    description = "HTTP server implementing restic's REST backup repository API",
    homepage = "https://github.com/restic/rest-server",
    repo = "https://github.com/restic/rest-server",
    docs = "https://github.com/restic/rest-server#usage",
    licenses = {"BSD-2-Clause"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "backup"},
    keywords = {"restic", "backup", "rest", "server"},
    programs = {"rest-server"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/restic/rest-server/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/restic/rest-server/releases/download/${tag}/rest-server_${version}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/restic/rest-server/releases/download/${tag}/rest-server_${version}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/restic/rest-server/releases/download/${tag}/rest-server_${version}_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/restic/rest-server/releases/download/${tag}/rest-server_${version}_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/restic/rest-server/releases/download/${tag}/rest-server_${version}_windows_amd64.tar.gz",
                        aarch64 = "https://github.com/restic/rest-server/releases/download/${tag}/rest-server_${version}_windows_arm64.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/restic/rest-server/releases/download/v${version}/rest-server_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.15.0" },
            ["0.15.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "822e3d7211077305ec358a8c6548ef46307ae53f71bc6a4a6da72ac53e35e007",
                    aarch64 = "1ed250ee1cc6229ca0d22085616292233d9714d4820bf5e4c37e1b29fc4de8ea",
                },
            },
        },
        macosx = {
            source = "https://github.com/restic/rest-server/releases/download/v${version}/rest-server_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.15.0" },
            ["0.15.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "d00e3476d604181f2fdbd826ff65fc150c16ae985b3b0f77b262df7e18b8a707",
                    aarch64 = "044d862050281581b4fa73c2c5386cfaa084345e644d7091d7528653ce447152",
                },
            },
        },
        windows = {
            source = "https://github.com/restic/rest-server/releases/download/v${version}/rest-server_${version}_windows_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.15.0" },
            ["0.15.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "4050198d746cd8e5fa1b248a07f819f6cb981afb69133b06cbb39b08e59f5dca",
                    aarch64 = "ac047dd2f4056155dbc6a4d9c28f3e7047844e4ee6c9f32785ffefc6e6d70568",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files(exe)
    return { exe, "LICENSE", "README.md", "CHANGELOG.md" }
end

function installed()
    return payload.present(required_files("rest-server"))
        or payload.present(required_files("rest-server.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local extracted = archive:match("([^/]+)%.tar%.gz$")
    payload.unpack { extracted = extracted }
    local exe = os.isfile(pkginfo.install_dir() .. "/rest-server.exe")
        and "rest-server.exe" or "rest-server"
    return payload.require(required_files(exe))
end

function config()
    xvm.add("rest-server", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("rest-server")
    return true
end
