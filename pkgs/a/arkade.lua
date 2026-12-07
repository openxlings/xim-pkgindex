-- Official standalone binaries; install only arkade, never any managed apps.
package = {
    spec = "2",
    name = "arkade",
    description = "Open source marketplace for developer tools and Kubernetes apps",
    homepage = "https://arkade.dev",
    authors = {"Alex Ellis"},
    licenses = {"MIT"},
    repo = "https://github.com/alexellis/arkade",
    docs = "https://github.com/alexellis/arkade#readme",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "developer-tools", "kubernetes"},
    keywords = {"arkade", "kubernetes", "marketplace", "tools"},
    programs = {"arkade"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/alexellis/arkade/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/alexellis/arkade/releases/download/${version}/arkade",
                            aarch64 = "https://github.com/alexellis/arkade/releases/download/${version}/arkade-arm64",
                        },
                        macosx = {
                            x86_64 = "https://github.com/alexellis/arkade/releases/download/${version}/arkade-darwin",
                            aarch64 = "https://github.com/alexellis/arkade/releases/download/${version}/arkade-darwin-arm64",
                        },
                        windows = {
                            x86_64 = "https://github.com/alexellis/arkade/releases/download/${version}/arkade.exe",
                        },
                    },
                },
            },
        },
    },

    -- SHA256 values match the official release sidecars and GitHub digests.
    -- Upstream does not publish Windows aarch64 binaries.
    xpm = {
        linux = {
            ["latest"] = { ref = "0.12.1" },
            ["0.12.1"] = {
                x86_64 = {
                    url = "https://github.com/alexellis/arkade/releases/download/0.12.1/arkade",
                    sha256 = "05234af9169844c90ac26d2eb69b1ea07f2fb665570d6ce0a1e44d26a4cc751a",
                },
                aarch64 = {
                    url = "https://github.com/alexellis/arkade/releases/download/0.12.1/arkade-arm64",
                    sha256 = "c44250cf82d2bc5db27916c2d26d2ba673fd8f6cd94420a189df7a3e3df75c99",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "0.12.1" },
            ["0.12.1"] = {
                x86_64 = {
                    url = "https://github.com/alexellis/arkade/releases/download/0.12.1/arkade-darwin",
                    sha256 = "e2e6917f3d472dbc991a6395447703e89b8e5d3533af7ace0c7b8da7030fed63",
                },
                aarch64 = {
                    url = "https://github.com/alexellis/arkade/releases/download/0.12.1/arkade-darwin-arm64",
                    sha256 = "a9aac116b10580c9c900a007fd51bcd3b5272946eb3513ba317eb810ad6475df",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "0.12.1" },
            ["0.12.1"] = {
                x86_64 = {
                    url = "https://github.com/alexellis/arkade/releases/download/0.12.1/arkade.exe",
                    sha256 = "50b9186d0d3cfeb5f356152d8efe3ae4df5df4e6b6b25b2284f90d9e4495bd24",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")

local function executable()
    return pkginfo.install_dir() .. (pkginfo.platform() == "windows" and "/arkade.exe" or "/arkade")
end

function installed()
    return fs.is_file(executable())
end

function install()
    fs.mkdir_p(pkginfo.install_dir())
    fs.move(pkginfo.install_file(), executable())
    if pkginfo.platform() ~= "windows" then
        fs.chmod(executable(), "+x")
    end
    assert(fs.is_file(executable()), "arkade: missing installed executable: " .. executable())
    return true
end

function config()
    xvm.add("arkade", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("arkade")
    return true
end
