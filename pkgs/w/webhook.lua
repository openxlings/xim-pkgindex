-- Official 2.8.3 archives checked against GitHub release asset SHA256 digests.
-- Linux binaries are static. Upstream has no macOS ARM64 or Windows archive.
package = {
    spec = "2",
    name = "webhook",
    description = "Lightweight incoming webhook server that runs user-defined commands",
    homepage = "https://github.com/adnanh/webhook",
    repo = "https://github.com/adnanh/webhook",
    docs = "https://github.com/adnanh/webhook/tree/master/docs",
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "network"},
    keywords = {"webhook", "http", "automation"},
    programs = {"webhook"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/adnanh/webhook/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/adnanh/webhook/releases/download/${tag}/webhook-linux-amd64.tar.gz",
                        aarch64 = "https://github.com/adnanh/webhook/releases/download/${tag}/webhook-linux-arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/adnanh/webhook/releases/download/${tag}/webhook-darwin-amd64.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/adnanh/webhook/releases/download/${version}/webhook-linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.8.3" },
            ["2.8.3"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "3cdf93f0615f11bfc575c158d0d613666394228f6e830ff6f792178933773f7b",
                    aarch64 = "960187f361ca49403e0d3fce546c0a1999095a4ee6934a57ab8fef3170f2ddc8",
                },
            },
        },
        macosx = {
            source = "https://github.com/adnanh/webhook/releases/download/${version}/webhook-darwin-${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.8.3" },
            ["2.8.3"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "28d061d35b34923ebab2fd8c7d7096bcecb5788e25b1c55a7bb318a5c1436e89",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

function installed()
    return payload.present{"webhook"}
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local extracted = archive:match("([^/]+)%.tar%.gz$")
    assert(extracted, "webhook: expected an official .tar.gz archive")
    payload.unpack{ extracted = extracted }
    payload.require{"webhook"}
    return true
end

function config()
    xvm.add("webhook", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("webhook")
    return true
end
