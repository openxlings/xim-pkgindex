-- Official Stripe CLI archives contain only stripe (or stripe.exe) at root.
-- v1.55.20: both Linux ELFs are static; the Windows PE imports kernel32.dll
-- only (no delay imports), so no additional runtime dependency is needed.
-- SHA256 values verified against the release's platform checksum manifests.
package = {
    spec = "2",
    name = "stripe",
    description = "Official command-line tool for developing and managing Stripe integrations",
    homepage = "https://stripe.com/docs/stripe-cli",
    authors = {"Stripe"},
    maintainers = {"stripe"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/stripe/stripe-cli",
    docs = "https://docs.stripe.com/stripe-cli",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "development"},
    keywords = {"stripe", "payments", "webhooks"},
    programs = {"stripe"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/stripe/stripe-cli/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/stripe/stripe-cli/releases/download/${tag}/stripe_${version}_linux_x86_64.tar.gz",
                            aarch64 = "https://github.com/stripe/stripe-cli/releases/download/${tag}/stripe_${version}_linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/stripe/stripe-cli/releases/download/${tag}/stripe_${version}_mac-os_x86_64.tar.gz",
                            aarch64 = "https://github.com/stripe/stripe-cli/releases/download/${tag}/stripe_${version}_mac-os_arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/stripe/stripe-cli/releases/download/${tag}/stripe_${version}_windows_x86_64.zip",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            ["latest"] = { ref = "1.56.0" },
            ["1.55.20"] = {
                x86_64 = {
                    url = "https://github.com/stripe/stripe-cli/releases/download/v1.55.20/stripe_1.55.20_linux_x86_64.tar.gz",
                    sha256 = "fe1354dc912bbed29c2ec0dd8e30f20d1346bce90ad51d08052603680cf0dd1f",
                },
                aarch64 = {
                    url = "https://github.com/stripe/stripe-cli/releases/download/v1.55.20/stripe_1.55.20_linux_arm64.tar.gz",
                    sha256 = "52641505347d34c18aa0c08e3cf9166abe30d398a3dc9109ec4cfbc6f51ee38e",
                },
            },
            ["1.56.0"] = {
                x86_64 = {
                    url = "https://github.com/stripe/stripe-cli/releases/download/v1.56.0/stripe_1.56.0_linux_x86_64.tar.gz",
                    sha256 = "85c1508970251f7d0e99938e3d76a05fb85c6cf7d81237c2e7eb4f13cf2cc367",
                },
                aarch64 = {
                    url = "https://github.com/stripe/stripe-cli/releases/download/v1.56.0/stripe_1.56.0_linux_arm64.tar.gz",
                    sha256 = "a79edc6544a4fc22cd67cd1934ef6c6dc1b17f661d40e7284fa4f18dbdfdeb43",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "1.56.0" },
            ["1.55.20"] = {
                x86_64 = {
                    url = "https://github.com/stripe/stripe-cli/releases/download/v1.55.20/stripe_1.55.20_mac-os_x86_64.tar.gz",
                    sha256 = "a95c2b98866e8b4e672858f2e8e8fa68b02667059784d323692bc68ce241a7d0",
                },
                aarch64 = {
                    url = "https://github.com/stripe/stripe-cli/releases/download/v1.55.20/stripe_1.55.20_mac-os_arm64.tar.gz",
                    sha256 = "043aafaa2b4bdb346ecf0e1edba8af1e5f4b4de77ea5d4a4217a17e5cde05417",
                },
            },
            ["1.56.0"] = {
                x86_64 = {
                    url = "https://github.com/stripe/stripe-cli/releases/download/v1.56.0/stripe_1.56.0_mac-os_x86_64.tar.gz",
                    sha256 = "f89fb33079f55775c4b36540cf487a6adc5726c463b3c84f7dfda88af61a99b7",
                },
                aarch64 = {
                    url = "https://github.com/stripe/stripe-cli/releases/download/v1.56.0/stripe_1.56.0_mac-os_arm64.tar.gz",
                    sha256 = "655c4cf90b99c4aa79175c3ee1a9b59f478b7b74cb57052a5b0c829db7c7e9e7",
                },
            },
        },
        -- Upstream does not publish a Windows arm64 archive.
        windows = {
            ["latest"] = { ref = "1.56.0" },
            ["1.55.20"] = {
                x86_64 = {
                    url = "https://github.com/stripe/stripe-cli/releases/download/v1.55.20/stripe_1.55.20_windows_x86_64.zip",
                    sha256 = "5bd611fcce804ee378b8d40ce259d518bbdef8907d52160ef7ec02895a8be116",
                },
            },
            ["1.56.0"] = {
                x86_64 = {
                    url = "https://github.com/stripe/stripe-cli/releases/download/v1.56.0/stripe_1.56.0_windows_x86_64.zip",
                    sha256 = "b38efb3d90eb4f2856092ee31e713e0496cc49425f0fc14f9a93c888e40d80bb",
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
    if payload.present({ "stripe" }) or payload.present({ "stripe.exe" }) then
        return pkginfo.version()
    end
    return false
end

function install()
    local archive = pkginfo.install_file()
    local windows = archive:match("%.zip$") ~= nil
    local dir = pkginfo.install_dir()
    if windows then
        payload.unpack{}
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({ "tar", "-xzf", archive, "-C", dir })
        shell.exec({ "chmod", "+x", dir .. "/stripe" })
    end
    payload.require({ windows and "stripe.exe" or "stripe" })
    return true
end

function config()
    xvm.add("stripe", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("stripe")
    return true
end
