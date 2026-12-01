-- Standard upstream raw binaries; no capabilities, privilege escalation or network changes.
package = {
    spec = "2",
    name = "nexttrace",
    description = "Visual traceroute CLI with network path and geolocation information",
    homepage = "https://www.nxtrace.org/",
    repo = "https://github.com/nxtrace/NTrace-core",
    docs = "https://github.com/nxtrace/NTrace-core#readme",
    authors = { "NextTrace contributors" },
    maintainers = { "nxtrace" },
    licenses = { "GPL-3.0" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "network" },
    keywords = { "nexttrace", "traceroute", "network", "diagnostics" },
    programs = { "nexttrace" },
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/nxtrace/NTrace-core/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/nxtrace/NTrace-core/releases/download/${tag}/nexttrace_linux_amd64",
                            aarch64 = "https://github.com/nxtrace/NTrace-core/releases/download/${tag}/nexttrace_linux_arm64",
                        },
                        macosx = {
                            x86_64 = "https://github.com/nxtrace/NTrace-core/releases/download/${tag}/nexttrace_darwin_amd64",
                            aarch64 = "https://github.com/nxtrace/NTrace-core/releases/download/${tag}/nexttrace_darwin_arm64",
                        },
                        windows = {
                            x86_64 = "https://github.com/nxtrace/NTrace-core/releases/download/${tag}/nexttrace_windows_amd64.exe",
                            aarch64 = "https://github.com/nxtrace/NTrace-core/releases/download/${tag}/nexttrace_windows_arm64.exe",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/nxtrace/NTrace-core/releases/download/v${version}/nexttrace_linux_${arch_alias}",
            ["latest"] = { ref = "1.7.6" },
            ["1.7.6"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "3868c8190c961b534b8f2d0ed528796fc48d46a818ee5268fe2dfc6aa44b3a5e",
                    aarch64 = "e4c4e818f6cebf8d8ee3df3976a304c8bac2bb3bea3160a23fd5bce18095c9e6",
                },
            },
        },
        macosx = {
            source = "https://github.com/nxtrace/NTrace-core/releases/download/v${version}/nexttrace_darwin_${arch_alias}",
            ["latest"] = { ref = "1.7.6" },
            ["1.7.6"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "a8fb1d06256bc5995a2cb5ee297443e36ea41da490d877d084217c66f6550e14",
                    aarch64 = "ca8b67282900454d853abfad9b610786e0c22738ab9b2277382ac60d30250155",
                },
            },
        },
        windows = {
            source = "https://github.com/nxtrace/NTrace-core/releases/download/v${version}/nexttrace_windows_${arch_alias}.exe",
            ["latest"] = { ref = "1.7.6" },
            ["1.7.6"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "799ffd16489a1dd600a98903492bd07e60c2329ead1e2382df73216b4879fa4f",
                    aarch64 = "b5d91246c53bd7dfa05359fd5d7df756a4a0d9e81b11a9e91bc153ab76bfdeb9",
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
    local windows = tostring(pkginfo.install_file() or ""):lower():match("%.exe$") ~= nil
    return { windows and "nexttrace.exe" or "nexttrace" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local target = pkginfo.install_dir() .. "/" .. required_files()[1]
    fs.mkdir_p(pkginfo.install_dir())
    os.mv(pkginfo.install_file(), target)
    if not target:match("%.exe$") then
        system.exec(string.format([[chmod +x "%s"]], target))
    end
    return payload.require(required_files())
end

function config()
    xvm.add("nexttrace", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("nexttrace")
    return true
end
