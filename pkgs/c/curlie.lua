-- curlie executes curl; limit support to the index's complete curl dependency matrix.
-- Upstream also publishes macOS and Windows ARM64, but xim:curl cannot satisfy them.
package = {
    spec = "2",
    name = "curlie",
    description = "The power of curl with HTTPie-style syntax and JSON formatting",
    homepage = "https://github.com/rs/curlie",
    repo = "https://github.com/rs/curlie",
    docs = "https://github.com/rs/curlie#usage",
    maintainers = {"https://github.com/rs/curlie/graphs/contributors"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "network", "tools"},
    keywords = {"curl", "http", "json", "httpie"},
    programs = {"curlie"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/rs/curlie/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/rs/curlie/releases/download/${tag}/curlie_${version}_linux_amd64.tar.gz",
                            aarch64 = "https://github.com/rs/curlie/releases/download/${tag}/curlie_${version}_linux_arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/rs/curlie/releases/download/${tag}/curlie_${version}_windows_amd64.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            deps = {"xim:curl@>=8.21.0"},
            source = "https://github.com/rs/curlie/releases/download/v${version}/curlie_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.8.2" },
            ["1.8.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "033d39a06d7a4320f923c49b488b89ec415c1901413ae85d26b9f7a09b38f1a1",
                    aarch64 = "570d505ad08e51ffe98e2ee39ee969cb340e846bc17a10ed2e4ba7a5e9d64c1a",
                },
            },
        },
        windows = {
            deps = {"xim:curl@>=8.21.0"},
            source = "https://github.com/rs/curlie/releases/download/v${version}/curlie_${version}_windows_amd64.zip",
            ["latest"] = { ref = "1.8.2" },
            ["1.8.2"] = {
                sha256 = {
                    x86_64 = "c9c722de200518bdde66ac1211fc10633fc21448dea90cb1f16e4f485a47fb56",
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

local function required_files(exe)
    return {exe, "LICENSE", "README.md"}
end

function installed()
    return payload.present(required_files("curlie"))
        or payload.present(required_files("curlie.exe"))
end

function install()
    local archive = pkginfo.install_file()
    local dir = pkginfo.install_dir()
    local is_win = archive:match("%.zip$") ~= nil
    if is_win then
        payload.unpack{}
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        system.exec(string.format([[tar -xzf "%s" -C "%s"]], archive, dir))
    end
    payload.require(required_files(is_win and "curlie.exe" or "curlie"))
    return true
end

function config()
    xvm.add("curlie", {bindir = pkginfo.install_dir()})
    return true
end

function uninstall()
    xvm.remove("curlie")
    return true
end
