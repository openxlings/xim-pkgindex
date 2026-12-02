-- Distribution - CNCF Distribution OCI registry server.
--
-- The v3.1.2 release provides flat Linux amd64/arm64 archives containing
-- registry, LICENSE and README.md. Both ELF binaries are statically linked
-- (no PT_INTERP or DT_NEEDED). Archive SHA-256 values below match the
-- upstream .sha256 sidecars, GitHub's release asset digests and downloaded bytes.
package = {
    spec = "2",

    name = "distribution",
    description = "CNCF Distribution OCI image registry server",
    homepage = "https://distribution.github.io/distribution/",
    licenses = {"Apache-2.0"},
    repo = "https://github.com/distribution/distribution",
    docs = "https://distribution.github.io/distribution/",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"containers", "registry", "oci", "tools"},
    keywords = {"distribution", "registry", "oci", "container", "docker"},
    programs = {"registry"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/distribution/distribution/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/distribution/distribution/releases/download/${tag}/registry_${version}_linux_amd64.tar.gz",
                            aarch64 = "https://github.com/distribution/distribution/releases/download/${tag}/registry_${version}_linux_arm64.tar.gz",
                        },
                    },
                    required = true,
                },
            },
        },
    },

    xpm = {
        linux = {
            ["latest"] = { ref = "3.1.2" },
            ["3.1.2"] = {
                x86_64 = {
                    url = "https://github.com/distribution/distribution/releases/download/v3.1.2/registry_3.1.2_linux_amd64.tar.gz",
                    sha256 = "40df2224d410f72ae425c3371873b078bbdbda3b8b612be9571f0e6751f3acc8",
                },
                aarch64 = {
                    url = "https://github.com/distribution/distribution/releases/download/v3.1.2/registry_3.1.2_linux_arm64.tar.gz",
                    sha256 = "09d26f88d2c0f161bd1b8bfc6c123571cc3d291dcca8af5477b3cacc4ec95e73",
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

local PAYLOAD_FILES = {"registry", "LICENSE", "README.md"}

function installed()
    return payload.present(PAYLOAD_FILES)
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then
        error("distribution: install_file is empty")
    end

    local dir = pkginfo.install_dir()
    local normalized = archive
    local parent = normalized:match("^(.*)/[^/]+$") or "."

    os.tryrm(dir)
    fs.mkdir_p(dir)

    if os.isfile(archive) then
        system.exec(string.format([[tar -xzf "%s" -C "%s"]], normalized, dir))
    else
        for _, name in ipairs(PAYLOAD_FILES) do
            if not os.isfile(parent .. "/" .. name) then
                error("distribution: archive and extracted file are missing: " .. name)
            end
        end
        for _, name in ipairs(PAYLOAD_FILES) do
            os.mv(parent .. "/" .. name, dir .. "/" .. name)
        end
    end

    if not os.isfile(dir .. "/registry") then
        error("distribution: extracted registry executable is missing")
    end
    system.exec(string.format([[chmod +x "%s"]], dir .. "/registry"))
    return payload.require(PAYLOAD_FILES)
end

function config()
    xvm.add("registry", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("registry")
    return true
end
