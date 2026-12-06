-- Official v0.3.19 release archives: all six downloads match their GitHub
-- release-asset SHA256 digests. Each contains a goreman_v<version>_<os>_<arch>
-- directory with goreman (goreman.exe on Windows), LICENSE and README.md.
package = {
    spec = "2",
    name = "goreman",
    description = "Foreman-compatible Procfile process manager written in Go",
    homepage = "https://github.com/mattn/goreman",
    repo = "https://github.com/mattn/goreman",
    docs = "https://github.com/mattn/goreman#readme",
    authors = {"Yasuhiro Matsumoto"},
    maintainers = {"mattn"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"development", "cli"},
    keywords = {"goreman", "foreman", "procfile", "process"},
    programs = {"goreman"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/mattn/goreman/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/mattn/goreman/releases/download/${tag}/goreman_${tag}_linux_amd64.tar.gz",
                            aarch64 = "https://github.com/mattn/goreman/releases/download/${tag}/goreman_${tag}_linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/mattn/goreman/releases/download/${tag}/goreman_${tag}_darwin_amd64.zip",
                            aarch64 = "https://github.com/mattn/goreman/releases/download/${tag}/goreman_${tag}_darwin_arm64.zip",
                        },
                        windows = {
                            x86_64 = "https://github.com/mattn/goreman/releases/download/${tag}/goreman_${tag}_windows_amd64.zip",
                            aarch64 = "https://github.com/mattn/goreman/releases/download/${tag}/goreman_${tag}_windows_arm64.zip",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/mattn/goreman/releases/download/v${version}/goreman_v${version}_linux_${arch_alias}.tar.gz",
            latest = { ref = "0.3.19" },
            ["0.3.19"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "3a295da503fc2113620c723f2be26f1322818f53575cf85c31a605d76e97f585",
                    aarch64 = "c09b580cd8c1f8a3e90928e02608f3ead02c87656368261f7f0514f724507b93",
                },
            },
        },
        macosx = {
            source = "https://github.com/mattn/goreman/releases/download/v${version}/goreman_v${version}_darwin_${arch_alias}.zip",
            latest = { ref = "0.3.19" },
            ["0.3.19"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "3e2e35c4b2472b95627bb52a431fcdd30d946fa94d17eb6a0c5e418a7ab39b72",
                    aarch64 = "cb80f6956f9679f5d859db79c48ccd02ffbe8d6d26015e7d2cc7db50695c7d18",
                },
            },
        },
        windows = {
            source = "https://github.com/mattn/goreman/releases/download/v${version}/goreman_v${version}_windows_${arch_alias}.zip",
            latest = { ref = "0.3.19" },
            ["0.3.19"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "59efb8a30769e40cc597f2c3bfebf364750acc142396ab9e9e763840a3ab3052",
                    aarch64 = "030d2fd99331a5c3d676ce0a822c077aba50fdb53d259c9e276c65f88b461f92",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files(executable)
    return { executable, "LICENSE", "README.md" }
end

function installed()
    return payload.present(required_files("goreman"))
        or payload.present(required_files("goreman.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local extracted = archive:match("([^/]+)%.tar%.gz$")
        or archive:match("([^/]+)%.zip$")
    assert(extracted, "goreman: unexpected archive name: " .. archive)
    payload.unpack({ extracted = extracted, strip = 1 })
    local executable = archive:find("_windows_", 1, true) and "goreman.exe" or "goreman"
    payload.require(required_files(executable))
    return true
end

function config()
    xvm.add("goreman", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("goreman")
    return true
end
