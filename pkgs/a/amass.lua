-- Official portable archives retain the executable, license, documentation,
-- and resources/ examples together. No enumeration, service, or configuration
-- setup is performed during installation.
package = {
    spec = "2",
    name = "amass",
    description = "In-depth attack surface mapping and asset discovery",
    homepage = "https://owasp.org/www-project-amass/",
    authors = {"OWASP Amass Project"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/owasp-amass/amass",
    docs = "https://github.com/owasp-amass/amass/tree/master/doc",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"security", "network", "tools"},
    keywords = {"amass", "owasp", "asset-discovery"},
    programs = {"amass"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/owasp-amass/amass/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/owasp-amass/amass/releases/download/${tag}/amass_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/owasp-amass/amass/releases/download/${tag}/amass_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/owasp-amass/amass/releases/download/${tag}/amass_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/owasp-amass/amass/releases/download/${tag}/amass_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/owasp-amass/amass/releases/download/${tag}/amass_windows_amd64.tar.gz",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/amass
                GLOBAL = "https://github.com/owasp-amass/amass/releases/download/v${version}/amass_linux_${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/amass/releases/download/${version}/amass_linux_${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "5.1.3" },
            ["5.1.3"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "4c12b725e4ce4981ece93a5e1566bd7391be1f349468856a79d31a43012ae201",
                    aarch64 = "02316f4e5703420cd86890c3c61f6d56ed10277d2bfea076d4e5cfd1a6b6099a",
                },
                revision = 1,
            },
        },
        macosx = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/amass
                GLOBAL = "https://github.com/owasp-amass/amass/releases/download/v${version}/amass_darwin_${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/amass/releases/download/${version}/amass_darwin_${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "5.1.3" },
            ["5.1.3"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "8b477f51ebe4c526c53250a3481b478e66d1bc2f4003b7d86540b65148bae124",
                    aarch64 = "dabf6b8a1de05769e7d6639a14a172065a4bf802dc56ae8081110ba63a16a456",
                },
                revision = 1,
            },
        },
        windows = {
            ["latest"] = { ref = "5.1.3" },
            ["5.1.3"] = {
                x86_64 = {
                    url = "https://github.com/owasp-amass/amass/releases/download/v5.1.3/amass_windows_amd64.tar.gz",
                    sha256 = "1ddc3fd322ea52f0d3f4e59bf3535f8c53e68ccd79ab0566168a66d6c54bc602",
                },
                revision = 1,
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function expected_files(ext)
    return {
        "amass" .. ext, "LICENSE", "README.md",
        "resources/config.yaml", "resources/datasources.yaml",
    }
end

function installed()
    return payload.present(expected_files(""))
        or payload.present(expected_files(".exe"))
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local root = assert(archive:match("([^/]+)%.tar%.gz$"), "amass: expected a tar.gz archive")
    payload.unpack{ extracted = root, strip = 1 }
    payload.require(expected_files(root:match("^amass_windows_") and ".exe" or ""))
    return true
end

function config()
    xvm.add("amass", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("amass")
    return true
end
