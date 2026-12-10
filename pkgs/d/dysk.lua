-- Official Canop/dysk v3.8.2 archives: downloaded and checked against both
-- the release's sha256sums and GitHub asset digests. Each archive contains
-- dysk-v<version>-<target>/ with the executable, license, manual and completions.
-- Linux musl binaries are static ELF files (no interpreter or DT_NEEDED).
-- The Windows GNU executable imports Windows/UCRT DLLs only, not MinGW DLLs.

package = {
    spec = "2",
    name = "dysk",
    description = "A filesystem information utility with tables, filters and JSON output",
    homepage = "https://dystroy.org/dysk",
    authors = {"Canop"},
    maintainers = {"https://github.com/Canop/dysk/graphs/contributors"},
    licenses = {"MIT"},
    repo = "https://github.com/Canop/dysk",
    docs = "https://dystroy.org/dysk",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "filesystem", "tools"},
    keywords = {"dysk", "df", "filesystems", "disk", "rust"},
    programs = {"dysk"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/Canop/dysk/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/Canop/dysk/releases/download/${tag}/dysk-v${version}-x86_64-unknown-linux-musl.tar.gz",
                            aarch64 = "https://github.com/Canop/dysk/releases/download/${tag}/dysk-v${version}-aarch64-unknown-linux-musl.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/Canop/dysk/releases/download/${tag}/dysk-v${version}-x86_64-apple-darwin.tar.gz",
                            aarch64 = "https://github.com/Canop/dysk/releases/download/${tag}/dysk-v${version}-aarch64-apple-darwin.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/Canop/dysk/releases/download/${tag}/dysk-v${version}-x86_64-pc-windows-gnu.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/Canop/dysk/releases/download/v${version}/dysk-v${version}-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "3.8.2" },
            ["3.8.2"] = {
                sha256 = {
                    x86_64 = "c049d9cf17ad06fcf9f1d4cf0cfca9f7d04aceaf0d800f0c300c058aa81390a3",
                    aarch64 = "1017a880c83cd37d9794c1ab2b02937b21dce2bd0684965cf7e787c7b6593b31",
                },
            },
        },
        macosx = {
            source = "https://github.com/Canop/dysk/releases/download/v${version}/dysk-v${version}-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "3.8.2" },
            ["3.8.2"] = {
                sha256 = {
                    x86_64 = "a43276096cdcffa1c997bfb4c1784c0a3eb0b7b1ded82c1bebb0d65181bfbeaa",
                    aarch64 = "0f28f093614fd9b48ab0a053768bc3b6551421cfa6cb06c3cd90db2c82ce2380",
                },
            },
        },
        windows = {
            source = "https://github.com/Canop/dysk/releases/download/v${version}/dysk-v${version}-${arch}-pc-windows-gnu.zip",
            ["latest"] = { ref = "3.8.2" },
            ["3.8.2"] = {
                sha256 = {
                    x86_64 = "4ad33528a87d7127546f8d84ec07a12d1d6b5109286bc168ddbad2646ca3a73e",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files(windows)
    return {
        windows and "dysk.exe" or "dysk", "LICENSE", "README.md", "CHANGELOG.md",
        "man/dysk.1", "completion/dysk.bash", "completion/dysk.fish",
        "completion/dysk.elv", "completion/_dysk",
    }
end

function installed()
    return payload.present(required_files(false)) or payload.present(required_files(true))
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then error("dysk: install_file is empty") end
    local normalized = archive:gsub("\\", "/")
    local stem = (normalized:match("([^/]+)$") or ""):gsub("%.tar%.gz$", ""):gsub("%.zip$", "")
    payload.unpack{ extracted = stem, strip = 1 }
    payload.require(required_files(normalized:match("%.zip$") ~= nil))
    return true
end

function config()
    xvm.add("dysk", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("dysk")
    return true
end
