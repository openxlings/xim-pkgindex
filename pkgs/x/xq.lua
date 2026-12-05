-- Official flat archives contain xq[.exe], LICENSE and README.md.
-- SHA256 values are from the upstream v1.5.1 checksums.txt manifest.
package = {
    spec = "2",
    name = "xq",
    description = "Format XML and HTML and extract content with XPath or CSS selectors",
    homepage = "https://github.com/sibprogrammer/xq",
    repo = "https://github.com/sibprogrammer/xq",
    docs = "https://github.com/sibprogrammer/xq#usage",
    authors = { "sibprogrammer" },
    licenses = { "MIT" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "cli" },
    keywords = { "xml", "html", "xpath", "css", "formatter" },
    programs = { "xq" },
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/sibprogrammer/xq/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/sibprogrammer/xq/releases/download/${tag}/xq_${version}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/sibprogrammer/xq/releases/download/${tag}/xq_${version}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/sibprogrammer/xq/releases/download/${tag}/xq_${version}_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/sibprogrammer/xq/releases/download/${tag}/xq_${version}_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/sibprogrammer/xq/releases/download/${tag}/xq_${version}_windows_amd64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/sibprogrammer/xq/releases/download/v${version}/xq_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.5.1" },
            ["1.5.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "40ec8915ca3809bc6cdd75eeacdeb8e31276f82bdaca1bfa0b4a5260d8416414",
                    aarch64 = "e69e382c6fb7c39457a0cbd7b088970cf0dced47c15c01596c78a403560289ca",
                },
            },
        },
        macosx = {
            source = "https://github.com/sibprogrammer/xq/releases/download/v${version}/xq_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.5.1" },
            ["1.5.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "7b8ddc308695ffca431c41c5bfc750dd5e32e6363c6964199246fbe7fef2ca68",
                    aarch64 = "855af44281b8892d237c3860b4e387c0f6ef20f4ff2e0d3fb8a7b81008408ac4",
                },
            },
        },
        windows = {
            source = "https://github.com/sibprogrammer/xq/releases/download/v${version}/xq_${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "1.5.1" },
            ["1.5.1"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "52ba9baba2bb74ea7711232419b2185cd046c8482a8e31c7f3cf942db4f94121",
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
    return { exe, "LICENSE", "README.md" }
end

function installed()
    return payload.present(required_files("xq"))
        or payload.present(required_files("xq.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    local windows = archive:match("%.zip$") ~= nil
    local exe = windows and "xq.exe" or "xq"
    if windows then
        payload.unpack{}
    else
        -- Flat tarballs have no single extracted directory to move.
        os.tryrm(dir)
        fs.mkdir_p(dir)
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
    end
    payload.require(required_files(exe))
    return true
end

function config()
    xvm.add("xq", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("xq")
    return true
end
