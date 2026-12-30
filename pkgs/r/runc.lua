-- Host: Linux namespaces and cgroups belong to the running kernel; this package
-- only installs the runtime binary and never creates containers or services.
-- Official static-PIE builds include libseccomp and libpathrs (no host libraries).
package = {
    spec = "2",
    name = "runc",
    description = "OCI container runtime for spawning and running Linux containers",
    type = "package",
    licenses = { "Apache-2.0", "LGPL-2.1-or-later", "MPL-2.0" },
    repo = "https://github.com/opencontainers/runc",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools" },
    keywords = { "containers", "oci", "runtime" },
    programs = { "runc" },
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/opencontainers/runc/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/opencontainers/runc/releases/download/${tag}/runc.amd64",
                        aarch64 = "https://github.com/opencontainers/runc/releases/download/${tag}/runc.arm64",
                    },
                } },
            },
        },
    },

    xpm = {
        source = "https://github.com/opencontainers/runc/releases/download/v${version}/runc.${arch_alias}",
        linux = {
            ["latest"] = { ref = "1.6.0" },
            ["1.6.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "84da88622bbfa6dcccf52262ef52e81847ff5831190be71fdc7db1358bd199a4",
                    aarch64 = "604f08e0fabd63a58853210cee48f1edd16aa79bbef15a1a7d8f07f9f4fe2f72",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.libxpkg.fs")
import("xim.pkgindex.payload")

local REQUIRED_FILES = { "runc" }

function installed()
    return payload.present(REQUIRED_FILES)
end

function install()
    local binary = pkginfo.install_file()
    if not os.isfile(binary) then
        error("runc: binary not found: " .. tostring(binary))
    end
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    os.mkdir(dir)
    -- Upstream publishes raw ELF files, not archives.
    os.mv(binary, dir .. "/runc")
    fs.chmod(dir .. "/runc", "755")
    payload.require(REQUIRED_FILES)
    return true
end

function config()
    xvm.add("runc", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("runc")
    return true
end
