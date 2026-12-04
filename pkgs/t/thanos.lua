-- Official Thanos distribution archives, with the standalone CLI used to run components.
package = {
    spec = "2",
    name = "thanos",
    description = "Highly available Prometheus setup with long-term metrics storage",
    homepage = "https://thanos.io/",
    repo = "https://github.com/thanos-io/thanos",
    docs = "https://thanos.io/tip/",
    authors = {"The Thanos Authors"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"monitoring", "observability", "tools"},
    keywords = {"prometheus", "thanos", "monitoring", "metrics", "observability"},
    programs = {"thanos"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/thanos-io/thanos/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/thanos-io/thanos/releases/download/${tag}/thanos-${version}.linux-amd64.tar.gz",
                            aarch64 = "https://github.com/thanos-io/thanos/releases/download/${tag}/thanos-${version}.linux-arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/thanos-io/thanos/releases/download/${tag}/thanos-${version}.darwin-amd64.tar.gz",
                            aarch64 = "https://github.com/thanos-io/thanos/releases/download/${tag}/thanos-${version}.darwin-arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/thanos-io/thanos/releases/download/${tag}/thanos-${version}.windows-amd64.tar.gz",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/thanos-io/thanos/releases/download/v${version}/thanos-${version}.linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.42.5" },
            ["0.42.5"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "df2b4dabc86e009bcf627166ab92441563aa39c58ea3ef859eba82811eca4e6b",
                    aarch64 = "f000297c891a554ed26c68158dc6a4fc659b30d4335e3ff9a476eb9f8b00a2f4",
                },
            },
        },
        macosx = {
            source = "https://github.com/thanos-io/thanos/releases/download/v${version}/thanos-${version}.darwin-${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.42.5" },
            ["0.42.5"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "88d766346186906febd7e4f114b16e74576210a83e0d908acb36eb9a17f00b55",
                    aarch64 = "84770d60ac5609f3095054c0ea886d6e7db34b8f175d11e1dcdaec7215052e72",
                },
            },
        },
        windows = {
            source = "https://github.com/thanos-io/thanos/releases/download/v${version}/thanos-${version}.windows-${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.42.5" },
            ["0.42.5"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "6f0940599cca98d0884ed7ca353e5863d89efbd40fa9ed6b7fbdd3872c750bf2",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function executable_files()
    local suffix = os.getenv("OS") == "Windows_NT" and ".exe" or ""
    return {"thanos" .. suffix}
end

function installed()
    return payload.present(executable_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local extracted = archive:match("([^/]+)$"):gsub("%.tar%.gz$", "")
    payload.unpack{ extracted = extracted }
    payload.require(executable_files())
    return true
end

function config()
    xvm.add("thanos", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("thanos")
    return true
end
