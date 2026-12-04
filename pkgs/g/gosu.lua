-- Official raw Linux binaries; SHA-256 values are from release 1.20 SHA256SUMS.
-- gosu is not a privilege elevator: changing identity requires existing Linux
-- credentials/capabilities. Never install it setuid/setgid or invoke sudo.
package = {
    spec = "2",
    name = "gosu",
    description = "Simple Linux user and group switching before exec",
    homepage = "https://github.com/tianon/gosu",
    authors = {"Tianon Gravi", "gosu contributors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/tianon/gosu",
    docs = "https://github.com/tianon/gosu#readme",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "utilities"},
    keywords = {"gosu", "containers", "user", "group", "exec"},
    programs = {"gosu"},
    xvm_enable = true,

    -- Direct upstream assets only; no equivalent CN mirror was verified.
    extensions = {
        autoupdate = {
            source = "https://github.com/tianon/gosu/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/tianon/gosu/releases/download/${tag}/gosu-amd64",
                        aarch64 = "https://github.com/tianon/gosu/releases/download/${tag}/gosu-arm64",
                    },
                } },
            },
        },
    },

    xpm = {
        source = "https://github.com/tianon/gosu/releases/download/${version}/gosu-${arch_alias}",
        linux = {
            ["latest"] = { ref = "1.20" },
            ["1.20"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "b1892636c281590f34bc63c1118f058cd9de66c4ea463772e3909672d8b302ac",
                    aarch64 = "c216cb762520edb5ab0acb21cb9bc4bcc5f1544d365e8952a21514f04ea233ee",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

function installed()
    return payload.present({ "gosu" })
end

function install()
    local source = pkginfo.install_file()
    if not os.isfile(source) then
        error("gosu: missing raw executable " .. tostring(source))
    end
    local dir = pkginfo.install_dir()
    fs.mkdir_p(dir)
    local target = dir .. "/gosu"
    os.cp(source, target)
    shell.exec({ "chmod", "0755", target })
    return payload.require({ "gosu" })
end

function config()
    xvm.add("gosu", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("gosu")
    return true
end
