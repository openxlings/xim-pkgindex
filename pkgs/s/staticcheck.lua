-- Staticcheck 2026.2.2 (Go module v0.8.2), verified against upstream release
-- sidecars, GitHub asset digests and downloaded bytes on 2026-12-04.
-- Both archives contain staticcheck/{staticcheck[.exe],LICENSE,LICENSE-THIRD-PARTY}.
-- Limit the matrix to the working xim:go dependency: Linux/Windows x86_64.
-- Upstream also ships Linux ARM64 and macOS, but no Windows ARM64 release asset.
package = {
    spec = "2",
    name = "staticcheck",
    description = "Advanced static analysis for Go programs",
    homepage = "https://staticcheck.dev",
    authors = {"Dominik Honnef"},
    licenses = {"MIT"},
    repo = "https://github.com/dominikh/go-tools",
    docs = "https://staticcheck.dev/docs/",
    type = "package",
    archs = {"x86_64"},
    status = "stable",
    categories = {"go", "lint", "tools"},
    keywords = {"staticcheck", "go", "golang", "static-analysis", "linter"},
    programs = {"staticcheck"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/dominikh/go-tools/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/dominikh/go-tools/releases/download/${tag}/staticcheck_linux_amd64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/dominikh/go-tools/releases/download/${tag}/staticcheck_windows_amd64.tar.gz",
                        },
                    },
                    required = true,
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/dominikh/go-tools/releases/download/${version}/staticcheck_linux_amd64.tar.gz",
            -- Pin the runtime toolchain verified with this analyzer release.
            deps = { runtime = {"xim:go@1.27.4"} },
            ["latest"] = { ref = "2026.2.2" },
            ["2026.2.2"] = {
                sha256 = {
                    x86_64 = "14c081e0f0d05b5a4d4c53fd3d357d4a5af9d20501465fefc9024ee828d3aa5c",
                },
            },
        },
        windows = {
            source = "https://github.com/dominikh/go-tools/releases/download/${version}/staticcheck_windows_amd64.tar.gz",
            deps = { runtime = {"xim:go@1.27.4"} },
            ["latest"] = { ref = "2026.2.2" },
            ["2026.2.2"] = {
                sha256 = {
                    x86_64 = "5f4f9491b41301e6a9d4de6f7542bd2efc1bfaf39e7cc52802d4db9e4a54e677",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files(exe)
    return {exe, "LICENSE", "LICENSE-THIRD-PARTY"}
end

function installed()
    return payload.present(required_files("staticcheck"))
        or payload.present(required_files("staticcheck.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file())
    local exe = archive:find("_windows_", 1, true) and "staticcheck.exe" or "staticcheck"
    payload.unpack{ extracted = "staticcheck", strip = 1 }
    payload.require(required_files(exe))
    return true
end

function config()
    xvm.add("staticcheck", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("staticcheck")
    return true
end
