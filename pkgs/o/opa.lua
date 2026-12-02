package = {
    spec = "2",
    name = "opa",
    description = "Open Policy Agent: general-purpose policy engine and Rego CLI",
    type = "package",
    licenses = {"Apache-2.0"},
    repo = "https://github.com/open-policy-agent/opa",
    homepage = "https://www.openpolicyagent.org/",
    docs = "https://www.openpolicyagent.org/docs",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"security", "tools"},
    keywords = {"policy", "rego", "authorization"},
    programs = {"opa"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/open-policy-agent/opa/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/open-policy-agent/opa/releases/download/${tag}/opa_linux_amd64",
                        aarch64 = "https://github.com/open-policy-agent/opa/releases/download/${tag}/opa_linux_arm64",
                    },
                    macosx = {
                        x86_64 = "https://github.com/open-policy-agent/opa/releases/download/${tag}/opa_darwin_amd64",
                        aarch64 = "https://github.com/open-policy-agent/opa/releases/download/${tag}/opa_darwin_arm64",
                    },
                    windows = {
                        x86_64 = "https://github.com/open-policy-agent/opa/releases/download/${tag}/opa_windows_amd64.exe",
                    },
                } },
            },
        },
    },

    -- SHA256 values are from the matching official v1.23.0 .sha256 sidecars.
    -- Linux uses the upstream ELF binaries, which are statically linked.
    xpm = {
        linux = {
            source = "https://github.com/open-policy-agent/opa/releases/download/v${version}/opa_linux_${arch_alias}",
            ["latest"] = { ref = "1.23.0" },
            ["1.23.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e017efe78c61f66c2a242b8493ddad9a94dd704d839cb806a857d7cdfed41ee5",
                    aarch64 = "ece9528770475698999b38b8372182e5d93e8d64b718a3e95afb87fc81ecd8a6",
                },
            },
        },
        macosx = {
            source = "https://github.com/open-policy-agent/opa/releases/download/v${version}/opa_darwin_${arch_alias}",
            ["latest"] = { ref = "1.23.0" },
            ["1.23.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "d62067007a9473aa9d7efc5936e901d7ef49afffdbcdadf23f5daa95045f9903",
                    aarch64 = "d20ed65d9aefffa419eb59a270f95f00104d98177649c292eb2761eaa1e03651",
                },
            },
        },
        windows = {
            source = "https://github.com/open-policy-agent/opa/releases/download/v${version}/opa_windows_${arch_alias}.exe",
            ["latest"] = { ref = "1.23.0" },
            ["1.23.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "ceac79fc9f9ee73a27429e8f291f8841d6638768db2e93be2bab277f5fdfaf1c",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")

function install()
    local source = pkginfo.install_file()
    local windows = source:match("%.exe$") ~= nil
    local dir = pkginfo.install_dir()
    local target = dir .. (windows and "/opa.exe" or "/opa")
    os.mkdir(dir)
    os.cp(source, target)
    if not windows then
        system.exec("chmod +x '" .. target:gsub("'", "'\\''") .. "'")
    end
    return os.isfile(target)
end

function config()
    xvm.add("opa", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("opa")
    return true
end
