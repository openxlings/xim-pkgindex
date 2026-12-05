package = {
    spec = "2",
    name = "firecracker",
    description = "A secure, lightweight virtual machine monitor for microVMs",
    homepage = "https://firecracker-microvm.github.io/",
    repo = "https://github.com/firecracker-microvm/firecracker",
    docs = "https://github.com/firecracker-microvm/firecracker/tree/main/docs",
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"virtualization", "cli", "tools"},
    keywords = {"firecracker", "microvm", "kvm", "serverless"},
    programs = {
        "firecracker", "jailer", "cpu-template-helper", "rebase-snap",
        "seccompiler-bin", "snapshot-editor",
    },
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/firecracker-microvm/firecracker/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/firecracker-microvm/firecracker/releases/download/${tag}/firecracker-${tag}-x86_64.tgz",
                        aarch64 = "https://github.com/firecracker-microvm/firecracker/releases/download/${tag}/firecracker-${tag}-aarch64.tgz",
                    },
                } },
            },
        },
    },

    xpm = {
        source = "https://github.com/firecracker-microvm/firecracker/releases/download/v${version}/firecracker-v${version}-${arch}.tgz",
        linux = {
            ["latest"] = { ref = "1.18.0" },
            ["1.18.0"] = {
                sha256 = {
                    x86_64 = "1ac8eec866dd5eea14efecf6323e22b23eea24054545338a5b34bc5bca6623cd",
                    aarch64 = "2a6130ff0338901ff9d7fbd73ce046c6b1c6123889dc84a34d678aa53bd0c0c2",
                },
            },
        },
    },
}
local programs = {
    "firecracker", "jailer", "cpu-template-helper", "rebase-snap",
    "seccompiler-bin", "snapshot-editor",
}

local cpu_templates = {"C3", "T2", "T2A", "T2CL", "T2S", "V1N1"}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local required_files = {"LICENSE", "NOTICE", "THIRD-PARTY", "firecracker_spec.yaml", "seccomp-filter.json"}
for _, name in ipairs(programs) do
    table.insert(required_files, name)
end
for _, name in ipairs(cpu_templates) do
    table.insert(required_files, name .. ".json")
end

function installed()
    return payload.present(required_files)
end

function install()
    -- Upstream .tgz files expand to release-v<version>-<arch>/, not the asset stem.
    local suffix = assert(pkginfo.install_file():match("firecracker%-(v[^/]+)%.tgz$"),
        "firecracker: expected an upstream firecracker-v<version>-<arch>.tgz archive")
    payload.unpack({ extracted = "release-" .. suffix })
    local dir = pkginfo.install_dir()
    for _, name in ipairs(programs) do
        os.mv(dir .. "/" .. name .. "-" .. suffix, dir .. "/" .. name)
        os.tryrm(dir .. "/" .. name .. "-" .. suffix .. ".debug")
    end
    os.mv(dir .. "/firecracker_spec-v" .. pkginfo.version() .. ".yaml", dir .. "/firecracker_spec.yaml")
    os.mv(dir .. "/seccomp-filter-" .. suffix .. ".json", dir .. "/seccomp-filter.json")
    for _, name in ipairs(cpu_templates) do
        os.mv(dir .. "/" .. name .. "-v" .. pkginfo.version() .. ".json", dir .. "/" .. name .. ".json")
    end
    -- The upstream manifest refers to the original version-suffixed filenames.
    os.tryrm(dir .. "/SHA256SUMS")
    return payload.require(required_files)
end

function config()
    -- VM execution requires a suitably configured Linux host and device access;
    -- installation never changes KVM/Nitro permissions, cgroups or host settings.
    for _, name in ipairs(programs) do
        xvm.add(name, { bindir = pkginfo.install_dir() })
    end
    return true
end

function uninstall()
    for _, name in ipairs(programs) do
        xvm.remove(name)
    end
    return true
end
