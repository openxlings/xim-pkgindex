-- Dedicated upstream CLI archives only; no Istio mesh/server is installed.
-- Linux amd64/arm64 are static Go ELF binaries, with no runtime library deps.
package = {
    spec = "2",
    name = "istioctl",
    description = "Istio command-line tool for analyzing and managing service mesh configuration",
    type = "package",
    licenses = {"Apache-2.0"},
    repo = "https://github.com/istio/istio",
    homepage = "https://istio.io/",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    programs = {"istioctl"},
    xvm_enable = true,
    ci = { mirror = true },

    xpm = {
        linux = {
            source = "https://github.com/istio/istio/releases/download/${version}/istioctl-${version}-linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.32.0" },
            ["1.32.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "4771175dec92527cd90ddc7edb3b3abcb32ca2f3bc32b31aa31e0b12ad36f897",
                    aarch64 = "6ddfad272f4faa34ef5177e568b7473de2b17ac0464668aea93bf8a450fbbc8a",
                },
            },
        },
        macosx = {
            source = "https://github.com/istio/istio/releases/download/${version}/istioctl-${version}-osx-${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.32.0" },
            ["1.32.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "898e7463d5930f5aaebc720d5ceca59b45164e07907f4269583371f96ad3cd96",
                    aarch64 = "7fae14feec588df5d57638c3a1477e92ee65b98ddc5b49da664a1bc776aa5dc3",
                },
            },
        },
        windows = {
            source = "https://github.com/istio/istio/releases/download/${version}/istioctl-${version}-win-${arch_alias}.zip",
            ["latest"] = { ref = "1.32.0" },
            ["1.32.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "5a72899c25aa74b03a2c82b1663b393cf47c282733aab58172f30c841699edb0",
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

local function required_files()
    return { os.getenv("OS") == "Windows_NT" and "istioctl.exe" or "istioctl" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    local exe = required_files()[1]
    local normalized = archive:gsub("\\", "/")
    local parent = normalized:match("^(.*)/[^/]+$") or "."
    os.tryrm(dir)

    -- Archives are flat: never move the shared runtimedir into this payload.
    if os.isfile(archive) then
        if normalized:match("%.zip$") then
            payload.unpack{}
        else
            fs.mkdir_p(dir)
            system.exec(string.format('tar -xzf "%s" -C "%s"', normalized, dir))
        end
    elseif os.isfile(parent .. "/" .. exe) then
        fs.mkdir_p(dir)
        os.mv(parent .. "/" .. exe, dir .. "/" .. exe)
    else
        error("istioctl: neither archive nor extracted executable exists")
    end

    payload.require(required_files())
    if exe == "istioctl" then
        system.exec(string.format('chmod +x "%s/istioctl"', dir))
    end
    return true
end

function config()
    xvm.add("istioctl", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("istioctl")
    return true
end
