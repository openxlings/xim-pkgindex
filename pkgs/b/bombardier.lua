-- SHA256 calculated from official release downloads; upstream publishes no
-- checksum/digest for v2.0.2. Keep updates manual until hashes are reviewed.
-- Linux payloads are static Go binaries and require no runtime packages.
package = {
    spec = "2",
    name = "bombardier",
    description = "Fast cross-platform HTTP(S) benchmarking tool",
    type = "package",
    licenses = {"MIT"},
    repo = "https://github.com/codesenberg/bombardier",
    homepage = "https://github.com/codesenberg/bombardier",
    docs = "https://github.com/codesenberg/bombardier#usage",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "tools"},
    keywords = {"bombardier", "http", "https", "benchmark"},
    programs = {"bombardier"},
    xvm_enable = true,
    xpm = {
        linux = {
            source = "https://github.com/codesenberg/bombardier/releases/download/v${version}/bombardier-linux-${arch_alias}",
            ["latest"] = { ref = "2.0.2" },
            ["2.0.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "d3dc4a9ecec3f8bd43f8c196ad533cb4b79ca55b11fc74c3184231e00a95bc0b",
                    aarch64 = "258025ea4dc183bbe3f4ccc7772de1faf2c73700e9f81aa5b84e0c1799d7323c",
                },
            },
        },
        macosx = {
            source = "https://github.com/codesenberg/bombardier/releases/download/v${version}/bombardier-darwin-${arch_alias}",
            ["latest"] = { ref = "2.0.2" },
            ["2.0.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "27def2847d80cdeec9c3a7fd21ef6be13fc5657c4ee9f61bdb86e307413d8d56",
                    aarch64 = "5d893be6e3e90d660c798b13f7616bdcee6954c04be4f34eb5b45a667e50e18b",
                },
            },
        },
        windows = {
            source = "https://github.com/codesenberg/bombardier/releases/download/v${version}/bombardier-windows-${arch_alias}.exe",
            ["latest"] = { ref = "2.0.2" },
            ["2.0.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "8a4559d5981b025523bb5144c4a8ae470b57049f7f27242227dfee71d2a17853",
                    aarch64 = "b3041dee4dab0c3210576b3e3ea54b2ab38c9a781dda459582f74af2d1e59872",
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

local function executable_name()
    return tostring(pkginfo.install_file()):lower():match("%.exe$")
        and "bombardier.exe" or "bombardier"
end

function installed()
    return payload.present{ executable_name() }
end

function install()
    local src = pkginfo.install_file()
    local dir = pkginfo.install_dir()
    local exe = executable_name()
    local target = dir .. "/" .. exe
    if not os.isfile(src) then
        error("bombardier: downloaded binary is missing: " .. tostring(src))
    end
    fs.mkdir_p(dir)
    os.mv(src, target)
    if exe == "bombardier" then
        system.exec(string.format([[chmod +x "%s"]], target))
    end
    payload.require{ exe }
    return true
end

function config()
    xvm.add("bombardier", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("bombardier")
    return true
end
