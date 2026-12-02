-- Official ordinary archives use the upstream default CGO_ENABLED=0 build on
-- every platform, without the sqlite build tag. Do not mix in _sqlite or
-- _static-nosqlite variants: those have different upstream build flags.
-- Database provisioning and starting the authorization server are user actions.
package = {
    spec = "2",
    name = "keto",
    description = "Ory permission and authorization server with relationship-based access control",
    homepage = "https://www.ory.sh/keto/",
    authors = {"Ory"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/ory/keto",
    docs = "https://www.ory.sh/docs/keto/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"security", "tools"},
    keywords = {"keto", "ory", "authorization", "permissions", "zanzibar"},
    programs = {"keto"},
    xvm_enable = true,

    -- Only official upstream assets; no equivalent CN mirror has been verified.
    extensions = {
        autoupdate = {
            source = "https://github.com/ory/keto/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/ory/keto/releases/download/${tag}/keto_${version}-linux_64bit.tar.gz",
                        aarch64 = "https://github.com/ory/keto/releases/download/${tag}/keto_${version}-linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/ory/keto/releases/download/${tag}/keto_${version}-macOS_64bit.tar.gz",
                        aarch64 = "https://github.com/ory/keto/releases/download/${tag}/keto_${version}-macOS_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/ory/keto/releases/download/${tag}/keto_${version}-windows_64bit.zip",
                        aarch64 = "https://github.com/ory/keto/releases/download/${tag}/keto_${version}-windows_arm64.zip",
                    },
                } },
            },
        },
    },

    -- SHA256 values are published in the official v26.2.0 checksums.txt.
    xpm = {
        source = "https://github.com/ory/keto/releases/download/v${version}/keto_${version}-${os}_${arch_alias}.${ext}",
        linux = {
            ["latest"] = { ref = "26.2.0" },
            ["26.2.0"] = {
                arch_alias = { x86_64 = "64bit", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "a6b9a29c8ca2ef851ba00eecbf191942bc738ff151d9244d8d1efb532fb58d71",
                    aarch64 = "4f9971b2bc00f6e6f6d345ccca44e18ff9a86974a53b9d1942c0bf08057072e8",
                },
            },
        },
        macosx = {
            source = "https://github.com/ory/keto/releases/download/v${version}/keto_${version}-macOS_${arch_alias}.tar.gz",
            ["latest"] = { ref = "26.2.0" },
            ["26.2.0"] = {
                arch_alias = { x86_64 = "64bit", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "04b626082a6b8ed85d9e02b6ea33956d03a279dad135495f665840216343f2f2",
                    aarch64 = "22e341fcdb16d843d83a090c401dfa460fb0338746a4be0fc698af55aae7147f",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "26.2.0" },
            ["26.2.0"] = {
                arch_alias = { x86_64 = "64bit", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "0527135ea694be5ec23e83423f3249f8fc008da7ea2ea92d3d6e1083cff6a86a",
                    aarch64 = "59dddf3dad0d31ec79a852d82bf48589e27c6773feb58909c1b49daaf9dffe8c",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files(exe)
    return { exe, "LICENSE", "README.md", "CHANGELOG.md" }
end

function installed()
    return payload.present(required_files("keto"))
        or payload.present(required_files("keto.exe"))
end

function install()
    local archive = pkginfo.install_file()
    local dir = pkginfo.install_dir()
    local is_windows = archive:match("%.zip$") ~= nil
    local exe = is_windows and "keto.exe" or "keto"

    -- All six archives are flat. Extract into this package's private directory,
    -- never move the shared download directory or rely on a guessed root name.
    if is_windows then
        payload.unpack{}
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
        system.exec(string.format('chmod +x "%s/keto"', dir))
    end
    payload.require(required_files(exe))
    return true
end

function config()
    xvm.add("keto", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("keto")
    return true
end
