package = {
    spec = "2",
    name = "wishlist",
    description = "SSH directory with a terminal interface for SSH and YAML configurations",
    homepage = "https://github.com/charmbracelet/wishlist",
    repo = "https://github.com/charmbracelet/wishlist",
    docs = "https://github.com/charmbracelet/wishlist#readme",
    authors = {"Charmbracelet"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "network"},
    keywords = {"wishlist", "ssh", "directory", "tui"},
    programs = {"wishlist"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/charmbracelet/wishlist/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/charmbracelet/wishlist/releases/download/${tag}/wishlist_${version}_Linux_x86_64.tar.gz",
                        aarch64 = "https://github.com/charmbracelet/wishlist/releases/download/${tag}/wishlist_${version}_Linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/charmbracelet/wishlist/releases/download/${tag}/wishlist_${version}_Darwin_x86_64.tar.gz",
                        aarch64 = "https://github.com/charmbracelet/wishlist/releases/download/${tag}/wishlist_${version}_Darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/charmbracelet/wishlist/releases/download/${tag}/wishlist_${version}_Windows_x86_64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/charmbracelet/wishlist/releases/download/v${version}/wishlist_${version}_Linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.15.2" },
            ["0.15.2"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "09b9bf4623b77b115e85403440122128a15edfc3021d3fac9f2c0ab01fb32555",
                    aarch64 = "8098b23e4e2464cf9507c58da572a9de396114c7bc9cda4eda7e3316d57754b9",
                },
            },
        },
        macosx = {
            source = "https://github.com/charmbracelet/wishlist/releases/download/v${version}/wishlist_${version}_Darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.15.2" },
            ["0.15.2"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "692f97e88c800f54696453b5ba3fcb6817ebad0f655f057d3794a8adbdc7c60e",
                    aarch64 = "733c360a25b3787e5b33576a406124867d8de42ee7be604e67ca2cdb9ba779c4",
                },
            },
        },
        windows = {
            source = "https://github.com/charmbracelet/wishlist/releases/download/v${version}/wishlist_${version}_Windows_x86_64.zip",
            ["latest"] = { ref = "0.15.2" },
            ["0.15.2"] = { sha256 = {
                x86_64 = "b0122f03751ba00bbc9678814d31319f823e9b0a3f4e0790f36f7c7e6e11e945",
            } },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    return { pkginfo.platform() == "windows" and "wishlist.exe" or "wishlist", "LICENSE" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local extracted = archive:match("([^/]+)%.tar%.gz$") or archive:match("([^/]+)%.zip$")
    payload.unpack { extracted = extracted, strip = 1 }
    return payload.require(required_files())
end

function config()
    xvm.add("wishlist", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("wishlist")
    return true
end
