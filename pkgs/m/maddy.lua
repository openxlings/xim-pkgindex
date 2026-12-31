-- Official static musl archives; SHA256 values match GitHub release asset digests.
-- Keep example configuration and service units inside the payload only.
-- No system configuration, service activation, accounts or mail storage are created.
package = {
    spec = "2",
    name = "maddy",
    description = "Composable all-in-one mail server with SMTP, IMAP and mail security protocols",
    homepage = "https://maddy.email",
    repo = "https://github.com/foxcpp/maddy",
    docs = "https://maddy.email/",
    authors = {"Max Mazurov and Maddy Mail Server contributors"},
    licenses = {"GPL-3.0-or-later"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "email"},
    keywords = {"maddy", "smtp", "imap", "email", "mail-server"},
    programs = {"maddy"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/foxcpp/maddy/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/foxcpp/maddy/releases/download/${tag}/maddy-${version}-x86_64-linux-musl.tar.zst",
                        aarch64 = "https://github.com/foxcpp/maddy/releases/download/${tag}/maddy-${version}-aarch64-linux-musl.tar.zst",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/foxcpp/maddy/releases/download/v${version}/maddy-${version}-${arch}-linux-musl.tar.zst",
            -- The client does not pre-extract .tar.zst; reuse the index's 7-Zip.
            deps = { build = { "xim:7zip@26.06" } },
            latest = { ref = "0.9.8" },
            ["0.9.8"] = {
                sha256 = {
                    x86_64 = "71774e8cf8cd205cb6887c2cfb82933aaf4ab9201da4db62c58f530df179e28c",
                    aarch64 = "e0819ef7d2b3d7ee7703a6c3d493f34c89cb613cfdaca5820df868d0842359f1",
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

local required_files = { "maddy", "maddy.conf", "systemd/maddy.service", "systemd/maddy@.service" }

function installed()
    return payload.present(required_files)
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local root = archive:match("([^/]+)%.tar%.zst$")
    if not root then error("maddy: unexpected archive path: " .. archive) end
    -- Beside the install directory, in the package's own: where the download lies is not this hook's to write.
    local dir = pkginfo.install_dir()
    local work = dir .. ".unpack"
    local sevenzip = assert(pkginfo.build_dep("7zip"), "maddy: missing xim:7zip build dependency")
    local extractor = sevenzip.path .. "/7zz"
    fs.remove(work)
    fs.mkdir(work)
    shell.exec { extractor, "x", "-y", "-bso0", "-bsp0", "-o" .. work, archive }
    shell.exec { extractor, "x", "-y", "-bso0", "-bsp0", "-o" .. work, work .. "/" .. root .. ".tar" }
    fs.remove(dir)
    fs.move(work .. "/" .. root, dir)
    fs.remove(work)
    return payload.require(required_files)
end

function config()
    xvm.add("maddy", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("maddy")
    return true
end
