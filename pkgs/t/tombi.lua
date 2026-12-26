-- tombi: TOML formatter, linter, and language server CLI (tombi-toml/tombi).
--
-- Verified against official upstream GitHub release `tombi-toml/tombi` v1.12.7
-- (published 2026-12-26). Every SHA-256 below matched both the GitHub release
-- asset digest and a local download:
--   * linux/x86_64    `tombi-cli-1.12.7-x86_64-unknown-linux-musl.tar.gz`
--                     Wrapper directory `tombi-cli-1.12.7-x86_64-unknown-linux-musl/tombi`.
--                     Static-PIE ELF (`DYN`, no `PT_INTERP`, zero `DT_NEEDED`).
--   * linux/aarch64   `tombi-cli-1.12.7-aarch64-unknown-linux-musl.tar.gz`
--                     Wrapper directory `tombi-cli-1.12.7-aarch64-unknown-linux-musl/tombi`.
--                     Static ELF (`EXEC`, no dynamic section, no `PT_INTERP`).
--   * macosx/x86_64   `tombi-cli-1.12.7-x86_64-apple-darwin.tar.gz`
--                     Wrapper directory `tombi-cli-1.12.7-x86_64-apple-darwin/tombi`.
--   * macosx/aarch64  `tombi-cli-1.12.7-aarch64-apple-darwin.tar.gz`
--                     Wrapper directory `tombi-cli-1.12.7-aarch64-apple-darwin/tombi`.
--   * windows/x86_64  `tombi-cli-1.12.7-x86_64-pc-windows-msvc.zip`
--                     Flat zip containing `tombi.exe` and `tombi.pdb`. Imports
--                     only Windows OS DLLs (no `VCRUNTIME140.dll`).
--   * windows/aarch64 `tombi-cli-1.12.7-aarch64-pc-windows-msvc.zip`
--                     Flat zip containing `tombi.exe` and `tombi.pdb`. Imports
--                     only Windows OS DLLs (no `VCRUNTIME140.dll`).
--
-- No verified institutional CN mirror exists, so only GLOBAL is declared with
-- `ci = { mirror = true }` to mark eligibility for a maintainer's `xlings-res`
-- copy.

package = {
    spec = "2",

    name = "tombi",
    description = "TOML formatter, linter, and language server",
    homepage = "https://tombi-toml.github.io/tombi/",
    licenses = {"MIT"},
    repo = "https://github.com/tombi-toml/tombi",
    docs = "https://tombi-toml.github.io/tombi/",
    ci = { mirror = true },

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"toml", "cli", "formatter", "linter", "lsp", "tools"},
    keywords = {"tombi", "toml", "format", "lint", "lsp", "cli", "rust"},

    programs = {"tombi"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/tombi-toml/tombi/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/tombi-toml/tombi/releases/download/${tag}/tombi-cli-${version}-x86_64-unknown-linux-musl.tar.gz",
                            aarch64 = "https://github.com/tombi-toml/tombi/releases/download/${tag}/tombi-cli-${version}-aarch64-unknown-linux-musl.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/tombi-toml/tombi/releases/download/${tag}/tombi-cli-${version}-x86_64-apple-darwin.tar.gz",
                            aarch64 = "https://github.com/tombi-toml/tombi/releases/download/${tag}/tombi-cli-${version}-aarch64-apple-darwin.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/tombi-toml/tombi/releases/download/${tag}/tombi-cli-${version}-x86_64-pc-windows-msvc.zip",
                            aarch64 = "https://github.com/tombi-toml/tombi/releases/download/${tag}/tombi-cli-${version}-aarch64-pc-windows-msvc.zip",
                        },
                    },
                    required = true,
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/tombi-toml/tombi/releases/download/v${version}/tombi-cli-${version}-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "1.12.7" },
            ["1.12.7"] = {
                sha256 = {
                    x86_64 = "5290a3849fdc877c1fc403ed424f2b065d3ff43fa34a40fa7d6df5432114c72d",
                    aarch64 = "4df3a04d485f35069b5a65a93b145aba386591473b8d6a0721e18b3266e90dad",
                },
            },
        },
        macosx = {
            source = "https://github.com/tombi-toml/tombi/releases/download/v${version}/tombi-cli-${version}-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "1.12.7" },
            ["1.12.7"] = {
                sha256 = {
                    x86_64 = "1de54fba2182e919404cbc77bb034b6ac1bdfbee184d9a41cbab53d334f588d8",
                    aarch64 = "0aa9a21ff6b5fd71bc7c22ff748d6fa90c49358d84ce2191adceab62fe4ba240",
                },
            },
        },
        windows = {
            source = "https://github.com/tombi-toml/tombi/releases/download/v${version}/tombi-cli-${version}-${arch}-pc-windows-msvc.zip",
            ["latest"] = { ref = "1.12.7" },
            ["1.12.7"] = {
                sha256 = {
                    x86_64 = "ffad50e16fd3e8fd69c128647e0c8de8964bdeed40a32d41ad5d84c7b5595652",
                    aarch64 = "1e98775cbf2ed19eaa1a9a7800cb3f21df916e550b481ca010a6ac57c6558b03",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

function install()
    local archive = tostring(pkginfo.install_file() or ""):gsub("\\", "/")
    local windows = archive:lower():match("%.zip$") ~= nil
    local exe = windows and "tombi.exe" or "tombi"
    if windows then
        payload.unpack{}
    else
        local stem = (archive:match("([^/]+)$") or ""):gsub("%.tar%.gz$", "")
        if stem == "" then
            error("tombi: cannot derive archive directory from " .. archive)
        end
        payload.unpack{ extracted = stem }
    end
    payload.require({ exe })
    return true
end

function config()
    xvm.add("tombi", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("tombi")
    return true
end
