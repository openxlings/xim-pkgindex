-- oxipng - Multithreaded lossless PNG optimizer written in Rust.
--
-- Verified against shssoichiro/oxipng release v10.2.1 (SHA-256 computed
-- from the downloaded official release archives):
--   linux/x86_64    oxipng-10.2.1-x86_64-unknown-linux-musl.tar.gz   (static-pie ELF, no DT_NEEDED)
--   linux/aarch64   oxipng-10.2.1-aarch64-unknown-linux-musl.tar.gz
--   macosx/x86_64   oxipng-10.2.1-x86_64-apple-darwin.tar.gz
--   macosx/aarch64  oxipng-10.2.1-aarch64-apple-darwin.tar.gz
--   windows/x86_64  oxipng-10.2.1-x86_64-pc-windows-msvc.zip
--
-- Upstream also publishes `i686-pc-windows-msvc` and `.deb` packages, which
-- are outside `archs`, and publishes no Windows ARM64 archive.
-- Every archive wraps its payload in a single top-level directory
-- (`oxipng-<ver>-<triple>/`) containing `oxipng`/`oxipng.exe`, `LICENSE`
-- (POSIX) or `LICENSE.txt` (Windows), `README.md`, `CHANGELOG.md`, `MANUAL.txt`.

package = {
    spec = "2",

    name = "oxipng",
    namespace = "shssoichiro",
    description = "Multithreaded lossless PNG optimizer written in Rust",
    licenses = {"MIT"},
    repo = "https://github.com/shssoichiro/oxipng",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"image", "media", "cli", "tools"},
    keywords = {"oxipng", "png", "optimizer", "lossless", "image", "cli", "rust"},

    programs = {"oxipng"},
    xvm_enable = true,

    -- Verified upstream release assets; no CN mirror has been verified.
    extensions = {
        autoupdate = {
            source = "https://github.com/shssoichiro/oxipng/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/shssoichiro/oxipng/releases/download/${tag}/oxipng-${version}-x86_64-unknown-linux-musl.tar.gz",
                            aarch64 = "https://github.com/shssoichiro/oxipng/releases/download/${tag}/oxipng-${version}-aarch64-unknown-linux-musl.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/shssoichiro/oxipng/releases/download/${tag}/oxipng-${version}-x86_64-apple-darwin.tar.gz",
                            aarch64 = "https://github.com/shssoichiro/oxipng/releases/download/${tag}/oxipng-${version}-aarch64-apple-darwin.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/shssoichiro/oxipng/releases/download/${tag}/oxipng-${version}-x86_64-pc-windows-msvc.zip",
                        },
                    },
                },
            },
        },
    },

    -- Linux x86_64 musl binary is static-pie linked (no DT_NEEDED / PT_INTERP).
    xpm = {
        linux = {
            source = {
                GLOBAL = "https://github.com/shssoichiro/oxipng/releases/download/v${version}/oxipng-${version}-${arch}-unknown-linux-musl.tar.gz",
            },
            ["latest"] = { ref = "10.2.1" },
            ["10.2.1"] = {
                sha256 = {
                    x86_64 = "1813750ef592c5350ca79c88f98b2c0876d05c826dc7156245256d4255c1ad17",
                    aarch64 = "ff21aa2a005b324c8dfbdf13cd2f469fb6728b27dacded82635824ecd12e3b35",
                },
            },
        },
        macosx = {
            source = {
                GLOBAL = "https://github.com/shssoichiro/oxipng/releases/download/v${version}/oxipng-${version}-${arch}-apple-darwin.tar.gz",
            },
            ["latest"] = { ref = "10.2.1" },
            ["10.2.1"] = {
                sha256 = {
                    x86_64 = "111883bbe42b25e01cb1ca41f39f8094e4830b173f0e42be342ecc4ca48f3131",
                    aarch64 = "7039fcfc78e8aa1ed2b57d848057a0296f082e92b3e1807ac65402d10d926764",
                },
            },
        },
        windows = {
            source = {
                GLOBAL = "https://github.com/shssoichiro/oxipng/releases/download/v${version}/oxipng-${version}-${arch}-pc-windows-msvc.zip",
            },
            ["latest"] = { ref = "10.2.1" },
            ["10.2.1"] = {
                sha256 = {
                    x86_64 = "7e940f83ee46874b73f53031f96a15834cb70b220af27391fb06fe7b4dd798e1",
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

function installed()
    return payload.present({ "oxipng", "LICENSE" })
        or payload.present({ "oxipng.exe", "LICENSE.txt" })
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then
        error("oxipng: install_file is empty")
    end

    local normalized = archive:gsub("\\", "/")
    local is_win = normalized:match("%.zip$") ~= nil
    local exe = is_win and "oxipng.exe" or "oxipng"
    local lic = is_win and "LICENSE.txt" or "LICENSE"
    local dir = pkginfo.install_dir()
    local basename = normalized:match("([^/]+)$") or normalized
    local stem = basename:gsub("%.tar%.gz$", ""):gsub("%.zip$", "")

    if is_win then
        payload.unpack{ extracted = { stem }, strip = 1 }
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        local parent = normalized:match("^(.*)/[^/]+$") or "."
        local extracted = parent .. "/" .. stem
        if os.isfile(archive) then
            system.exec(string.format([[tar -xzf "%s" --strip-components=1 -C "%s"]], normalized, dir))
        elseif os.isdir(extracted) then
            os.mv(extracted, dir)
        else
            error("oxipng: neither archive (" .. archive .. ") nor extracted directory (" .. extracted .. ") exists")
        end
        if os.isfile(dir .. "/" .. exe) then
            system.exec(string.format([[chmod +x "%s"]], dir .. "/" .. exe))
        end
    end

    payload.require({ exe, lic })
    return true
end

function config()
    xvm.add("oxipng", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("oxipng")
    return true
end
