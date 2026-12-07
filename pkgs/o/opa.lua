-- Official standalone CLI binaries; Linux uses upstream's static builds.
-- SHA256 values are from the matching v1.23.0 release .sha256 sidecars.
-- Upstream does not publish a Windows ARM64 binary.
package = {
    spec = "2",
    name = "opa",
    description = "Open Policy Agent: policy evaluation with the Rego language",
    homepage = "https://www.openpolicyagent.org/",
    repo = "https://github.com/open-policy-agent/opa",
    docs = "https://www.openpolicyagent.org/docs/",
    authors = {"Open Policy Agent contributors"},
    maintainers = {"open-policy-agent"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "security"},
    keywords = {"opa", "rego", "policy", "authorization"},
    programs = {"opa"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/open-policy-agent/opa/releases",
            verify = "sha256-sidecar",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/open-policy-agent/opa/releases/download/${tag}/opa_linux_amd64_static",
                            aarch64 = "https://github.com/open-policy-agent/opa/releases/download/${tag}/opa_linux_arm64_static",
                        },
                        macosx = {
                            x86_64 = "https://github.com/open-policy-agent/opa/releases/download/${tag}/opa_darwin_amd64",
                            aarch64 = "https://github.com/open-policy-agent/opa/releases/download/${tag}/opa_darwin_arm64",
                        },
                        windows = {
                            x86_64 = "https://github.com/open-policy-agent/opa/releases/download/${tag}/opa_windows_amd64.exe",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/open-policy-agent/opa/releases/download/v${version}/opa_linux_${arch_alias}_static",
            ["latest"] = { ref = "1.23.0" },
            ["1.23.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "5a3fe2aee94c370a5cdf59acca2101e2a48ae17d2cf911d45f0af6cdd3fe4e6a",
                    aarch64 = "488a597d39a09eb2909663f75d6ab918bcf38cd31a67c4475eb73313938fbd6b",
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

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

function installed()
    return payload.present({"opa"}) or payload.present({"opa.exe"})
end

function install()
    local source = pkginfo.install_file()
    local windows = tostring(source):lower():match("%.exe$") ~= nil
    local executable = windows and "opa.exe" or "opa"
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(source, dir .. "/" .. executable)
    if not windows then
        shell.exec({"chmod", "+x", dir .. "/" .. executable})
    end
    return payload.require({executable})
end

function config()
    xvm.add("opa")
    return true
end

function uninstall()
    xvm.remove("opa")
    return true
end
