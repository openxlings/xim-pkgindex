package = {
    spec = "2",
    name = "diun",
    description = "Receive notifications when an image is updated on a Docker registry",
    homepage = "https://crazymax.dev/diun/",
    repo = "https://github.com/crazy-max/diun",
    docs = "https://crazymax.dev/diun/",
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "containers"},
    keywords = {"diun", "docker", "registry", "notifications"},
    programs = {"diun"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/crazy-max/diun/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/crazy-max/diun/releases/download/v${version}/diun_${version}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/crazy-max/diun/releases/download/v${version}/diun_${version}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/crazy-max/diun/releases/download/v${version}/diun_${version}_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/crazy-max/diun/releases/download/v${version}/diun_${version}_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/crazy-max/diun/releases/download/v${version}/diun_${version}_windows_amd64.zip",
                        aarch64 = "https://github.com/crazy-max/diun/releases/download/v${version}/diun_${version}_windows_arm64.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/crazy-max/diun/releases/download/v${version}/diun_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "4.34.0" },
            ["4.34.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e15902c470b81b6df9b81800db40b7fd5da737c9869aeb3cd6e82a7438c422a1",
                    aarch64 = "8ca10517e4407840c60cb4c5cc7bb72bfb26590c49e0d67cb383dff98c51c23c",
                },
            },
        },
        macosx = {
            source = "https://github.com/crazy-max/diun/releases/download/v${version}/diun_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "4.34.0" },
            ["4.34.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "4de2d2c439f324464c3329c7c514a7ab4493dfd433bb7c02456309b2e0ebf90e",
                    aarch64 = "983d659776442faba8799dac1f1ae0f4a5178aa43195cf3deea956d749cace47",
                },
            },
        },
        windows = {
            source = "https://github.com/crazy-max/diun/releases/download/v${version}/diun_${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "4.34.0" },
            ["4.34.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "0b8ee6f41f14912047b6cc1689850ec90bad06fd5d20def647e97a852df2adcf",
                    aarch64 = "6c7a492c06f5602e5ba0cfbbd3270ac92fc89dec2c7e36c01bbf950a1da25409",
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

local function required_files()
    local exe = pkginfo.platform() == "windows" and "diun.exe" or "diun"
    return { exe, "LICENSE", "README.md", "CHANGELOG.md" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = pkginfo.install_file()
    local dir = pkginfo.install_dir()
    -- Upstream archives are flat. Only land the CLI and its documentation;
    -- do not start the server or create Docker/user configuration.
    if pkginfo.platform() == "windows" then
        payload.unpack{}
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        if os.isfile(archive) then
            shell.exec({ "tar", "-xzf", archive, "-C", dir })
        else
            local normalized = archive:gsub("\\", "/")
            local parent = normalized:match("^(.*)/[^/]+$") or "."
            for _, rel in ipairs(required_files()) do
                os.mv(parent .. "/" .. rel, dir .. "/" .. rel)
            end
        end
        shell.exec({ "chmod", "+x", dir .. "/diun" })
    end
    payload.require(required_files())
    return true
end

function config()
    xvm.add("diun", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("diun")
    return true
end
