-- Official v4.39.28 archives are flat and include the executable, example
-- configuration, and inert systemd/sysusers/tmpfiles templates. None are
-- installed outside this payload, activated, or copied into user configuration.
-- public_html and locales are embedded (upstream internal/server/asset.go).
-- Both GNU ELFs need only glibc libraries (maximum GLIBC_2.28); the musl
-- alternatives are dynamically linked too, not standalone static binaries.
-- Use the declared glibc runtime and xvm's ELF relocation, never the host libc.
-- Upstream publishes no macOS/Windows binaries for this release.
package = {
    spec = "2",
    name = "authelia",
    description = "Authentication and authorization server with offline cryptographic tools",
    homepage = "https://www.authelia.com/",
    repo = "https://github.com/authelia/authelia",
    docs = "https://www.authelia.com/overview/prologue/introduction/",
    maintainers = {"authelia"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"security", "tools"},
    keywords = {"authentication", "authorization", "sso", "openid", "crypto"},
    programs = {"authelia"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/authelia/authelia/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/authelia/authelia/releases/download/${tag}/authelia-${tag}-linux-amd64.tar.gz",
                            aarch64 = "https://github.com/authelia/authelia/releases/download/${tag}/authelia-${tag}-linux-arm64.tar.gz",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            deps = {
                build = {"xim:patchelf@0.19.3"},
                runtime = {"xim:glibc@>=2.39"},
            },
            source = "https://github.com/authelia/authelia/releases/download/v${version}/authelia-v${version}-linux-${arch_alias}.tar.gz",
            ["latest"] = {ref = "4.39.28"},
            ["4.39.28"] = {
                arch_alias = {x86_64 = "amd64", aarch64 = "arm64"},
                sha256 = {
                    x86_64 = "e8ad9ff965cbf3b93138945e13cb4b7874c999c254772b2bb77952863177699c",
                    aarch64 = "089f3f8bdcba962024e15283811256cea28032d1cdccc56cf4e4c1b284022faa",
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
    return {
        "authelia", "config.template.yml", "authelia.service", "authelia@.service",
        "authelia.sysusers.conf", "authelia.tmpfiles.conf", "authelia.tmpfiles.config.conf",
    }
end

function installed()
    return payload.present(required_files())
end

function install()
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    shell.exec({"tar", "-xzf", pkginfo.install_file(), "-C", dir})
    shell.exec({"chmod", "+x", dir .. "/authelia"})
    payload.require(required_files())
    return true
end

function config()
    xvm.add("authelia", {bindir = pkginfo.install_dir()})
    return true
end

function uninstall()
    xvm.remove("authelia")
    return true
end
