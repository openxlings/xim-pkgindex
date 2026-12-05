-- Official standalone cfssl command; companion utilities are separate assets.
-- Linux binaries are static Go executables (CGO_ENABLED=0 upstream).
package = {
    spec = "2",
    name = "cfssl",
    description = "Cloudflare's PKI and TLS command-line toolkit",
    homepage = "https://github.com/cloudflare/cfssl",
    authors = {"Cloudflare"},
    licenses = {"BSD-2-Clause"},
    repo = "https://github.com/cloudflare/cfssl",
    docs = "https://github.com/cloudflare/cfssl#readme",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"security", "tools"},
    keywords = {"cfssl", "pki", "tls", "certificates"},
    programs = {"cfssl"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/cloudflare/cfssl/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/cloudflare/cfssl/releases/download/v${version}/cfssl_${version}_linux_amd64",
                            aarch64 = "https://github.com/cloudflare/cfssl/releases/download/v${version}/cfssl_${version}_linux_arm64",
                        },
                        macosx = {
                            x86_64 = "https://github.com/cloudflare/cfssl/releases/download/v${version}/cfssl_${version}_darwin_amd64",
                            aarch64 = "https://github.com/cloudflare/cfssl/releases/download/v${version}/cfssl_${version}_darwin_arm64",
                        },
                        windows = {
                            x86_64 = "https://github.com/cloudflare/cfssl/releases/download/v${version}/cfssl_${version}_windows_amd64.exe",
                        },
                    },
                    required = true,
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/cloudflare/cfssl/releases/download/v${version}/cfssl_${version}_linux_${arch_alias}",
            ["latest"] = { ref = "1.7.2" },
            ["1.7.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "1b48416f782180ba3b9bb5ac5be2612a430008d0455a108149db26b0a94ad200",
                    aarch64 = "2cac637448ff67eb4d81a8305ada466fa5fb14c4ec1eef6d31794722c3f1860c",
                },
            },
        },
        macosx = {
            source = "https://github.com/cloudflare/cfssl/releases/download/v${version}/cfssl_${version}_darwin_${arch_alias}",
            ["latest"] = { ref = "1.7.2" },
            ["1.7.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "6d2fb8559421a7750de10022d68bd903fd36abe917e58077beac5bf716e56700",
                    aarch64 = "ca2c769179bd3034d40c7fb1a7d632a684274aa4cc85e6e74b2703e68e1713b7",
                },
            },
        },
        windows = {
            source = "https://github.com/cloudflare/cfssl/releases/download/v${version}/cfssl_${version}_windows_amd64.exe",
            ["latest"] = { ref = "1.7.2" },
            ["1.7.2"] = {
                sha256 = { x86_64 = "9e2776462648558893481553543a6ff30eea01c3654d65fe9b9cd5b5299a60c5" },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")

local function executable()
    return tostring(pkginfo.install_file()):lower():match("%.exe$") and "cfssl.exe" or "cfssl"
end

function installed()
    return os.isfile(pkginfo.install_dir() .. "/" .. executable())
end

function install()
    local dir = pkginfo.install_dir()
    local binary = executable()
    local target = dir .. "/" .. binary
    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(pkginfo.install_file(), target)
    if binary == "cfssl" then
        system.exec(string.format('chmod +x "%s"', target))
    end
    assert(os.isfile(target), "cfssl: missing executable: " .. target)
    return true
end

function config()
    xvm.add("cfssl", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("cfssl")
    return true
end
