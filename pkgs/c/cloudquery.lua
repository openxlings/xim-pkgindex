-- CloudQuery CLI, not the separately versioned transformer plugin releases.
--
-- Verified against the official cli-v6.51.1 release and checksums.txt:
--   linux   x86_64, aarch64  cloudquery_linux_{amd64,arm64}
--   macosx  x86_64, aarch64  cloudquery_darwin_{amd64,arm64}
--   windows x86_64          cloudquery_windows_amd64.exe (no Windows arm64 asset)
-- Each resource is the standalone executable (not the same-named .zip).
-- Linux ELFs are static (no dynamic section); Windows imports only kernel32.dll.
-- macOS loads only OS libraries/frameworks: libSystem, libresolv,
-- CoreFoundation and Security. No additional xpkg runtime dependencies are needed.

package = {
    spec = "2",

    name = "cloudquery",
    description = "Cloud asset inventory and data pipeline CLI",
    homepage = "https://www.cloudquery.io/",
    authors = {"CloudQuery"},
    maintainers = {"cloudquery"},
    licenses = {"MPL-2.0"},
    repo = "https://github.com/cloudquery/cloudquery",
    docs = "https://www.cloudquery.io/docs/cli/",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cloud", "security", "data", "cli", "tools"},
    keywords = {"cloudquery", "cloud", "inventory", "security", "finops", "cli"},

    programs = {"cloudquery"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/cloudquery/cloudquery/releases",
            tag = "cli-v${version}",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/cloudquery/cloudquery/releases/download/${tag}/cloudquery_linux_amd64",
                            aarch64 = "https://github.com/cloudquery/cloudquery/releases/download/${tag}/cloudquery_linux_arm64",
                        },
                        macosx = {
                            x86_64 = "https://github.com/cloudquery/cloudquery/releases/download/${tag}/cloudquery_darwin_amd64",
                            aarch64 = "https://github.com/cloudquery/cloudquery/releases/download/${tag}/cloudquery_darwin_arm64",
                        },
                        windows = {
                            x86_64 = "https://github.com/cloudquery/cloudquery/releases/download/${tag}/cloudquery_windows_amd64.exe",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = {
                GLOBAL = "https://github.com/cloudquery/cloudquery/releases/download/cli-v${version}/cloudquery_linux_${arch_alias}",
            },
            ["latest"] = { ref = "6.51.1" },
            ["6.51.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "918d1efb2a9da81f6218a4333a8b63cb222ed6e2e8adc4e87816a5602aa4feb4",
                    aarch64 = "2931f70b64212a94ed48802c3e527a343af381d7f5b0a176ecb1ea17a2bea165",
                },
            },
        },
        macosx = {
            source = {
                GLOBAL = "https://github.com/cloudquery/cloudquery/releases/download/cli-v${version}/cloudquery_darwin_${arch_alias}",
            },
            ["latest"] = { ref = "6.51.1" },
            ["6.51.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "57592cae02ba434abcfbec63d18d72532345b6b37fe883439a2e75622c4deb56",
                    aarch64 = "e645a8488de43af3ab3e13fa49d8a18bbfda165f12a9f621598bbdcf3e152abf",
                },
            },
        },
        windows = {
            source = {
                GLOBAL = "https://github.com/cloudquery/cloudquery/releases/download/cli-v${version}/cloudquery_windows_${arch_alias}.exe",
            },
            ["latest"] = { ref = "6.51.1" },
            ["6.51.1"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "31ccf8808561ba47fc3c9e56b7d39e174fec431b3d1dcc9e86d0590d0c16f479",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")

local function is_windows_payload(file)
    return tostring(file):lower():match("%.exe$") ~= nil
end

function installed()
    local dir = pkginfo.install_dir()
    return os.isfile(dir .. "/cloudquery") or os.isfile(dir .. "/cloudquery.exe")
end

function install()
    local src = pkginfo.install_file()
    local dir = pkginfo.install_dir()
    local windows = is_windows_payload(src)
    local target = dir .. (windows and "/cloudquery.exe" or "/cloudquery")

    if not os.isfile(src) then
        error("cloudquery: downloaded executable not found at " .. tostring(src))
    end

    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(src, target)
    if not windows then
        system.exec(string.format([[chmod +x "%s"]], target))
    end
    if not os.isfile(target) then
        error("cloudquery: executable missing after install at " .. target)
    end
    return true
end

function config()
    xvm.add("cloudquery", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("cloudquery")
    return true
end
