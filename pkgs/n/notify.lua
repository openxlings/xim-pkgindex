-- Official v1.0.7 flat zip archives were downloaded for all six targets and
-- matched notify_1.0.7_checksums.txt. Each contains notify[.exe], LICENSE.md
-- and README.md; Linux executables are statically linked Go binaries.
package = {
    spec = "2",
    name = "notify",
    description = "Stream tool output to notification providers and custom webhooks",
    homepage = "https://github.com/projectdiscovery/notify",
    repo = "https://github.com/projectdiscovery/notify",
    docs = "https://github.com/projectdiscovery/notify#readme",
    authors = { "projectdiscovery" },
    licenses = { "MIT" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "cli" },
    keywords = { "notification", "webhook", "stdin" },
    programs = { "notify" },
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/projectdiscovery/notify/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/projectdiscovery/notify/releases/download/${tag}/notify_${version}_linux_amd64.zip",
                        aarch64 = "https://github.com/projectdiscovery/notify/releases/download/${tag}/notify_${version}_linux_arm64.zip",
                    },
                    macosx = {
                        x86_64 = "https://github.com/projectdiscovery/notify/releases/download/${tag}/notify_${version}_macOS_amd64.zip",
                        aarch64 = "https://github.com/projectdiscovery/notify/releases/download/${tag}/notify_${version}_macOS_arm64.zip",
                    },
                    windows = {
                        x86_64 = "https://github.com/projectdiscovery/notify/releases/download/${tag}/notify_${version}_windows_amd64.zip",
                        aarch64 = "https://github.com/projectdiscovery/notify/releases/download/${tag}/notify_${version}_windows_arm64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/projectdiscovery/notify/releases/download/v${version}/notify_${version}_linux_${arch_alias}.zip",
            ["latest"] = { ref = "1.0.7" },
            ["1.0.7"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "063c65e3cc1df26e19278c01e5b9ff8c9e3beec4b23b256b389d7c9314fa9f1f",
                    aarch64 = "40cdfd87077802a839842e921487d9b120d51f24a46a8b29cf54ce5bdad0eb2f",
                },
            },
        },
        macosx = {
            source = "https://github.com/projectdiscovery/notify/releases/download/v${version}/notify_${version}_macOS_${arch_alias}.zip",
            ["latest"] = { ref = "1.0.7" },
            ["1.0.7"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "ebe208e0cee2bbb5b671dd11b6b674135b4786f5a8152f16d327cef08349bd96",
                    aarch64 = "3be4553416ba61726ad3e09ceb9e747e1fe4571d552130cd1c51d39a87ba0aa3",
                },
            },
        },
        windows = {
            source = "https://github.com/projectdiscovery/notify/releases/download/v${version}/notify_${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "1.0.7" },
            ["1.0.7"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "1480b43f2e6c961c68fc3cbdf69772c168ca70049e849925d854c2cb4d96a570",
                    aarch64 = "047a773e764ca7ebe12360a6966b34a08a8e8aa4bfa5275307e815d899774b53",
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

local function required_files(exe)
    return { exe, "LICENSE.md", "README.md" }
end

function installed()
    return payload.present(required_files("notify"))
        or payload.present(required_files("notify.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    local windows = archive:match("_windows_") ~= nil
    if windows then
        payload.unpack{}
    else
        -- Flat archives share a download directory: extract only our archive.
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({ "unzip", "-q", "-o", archive, "-d", dir })
        shell.exec({ "chmod", "+x", dir .. "/notify" })
    end
    payload.require(required_files(windows and "notify.exe" or "notify"))
    return true
end

function config()
    xvm.add("notify", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("notify")
    return true
end
