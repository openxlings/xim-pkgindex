-- Official CLI archives retain zerocode/zerorelay companions and web/dist;
-- only zeroclaw is routed. No onboarding, model download, or service setup.
-- v0.9.0 checksums: upstream release SHA256SUMS (verified 2026-12-02).
package = {
    spec = "2",
    name = "zeroclaw",
    description = "Rust-based autonomous AI assistant CLI and agent runtime",
    homepage = "https://github.com/zeroclaw-labs/zeroclaw",
    repo = "https://github.com/zeroclaw-labs/zeroclaw",
    docs = "https://github.com/zeroclaw-labs/zeroclaw#readme",
    authors = { "zeroclaw-labs" },
    licenses = { "MIT", "Apache-2.0" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "ai", "tools" },
    keywords = { "zeroclaw", "agent", "assistant", "cli", "rust" },
    programs = { "zeroclaw" },
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/zeroclaw-labs/zeroclaw/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/zeroclaw-labs/zeroclaw/releases/download/${tag}/zeroclaw-x86_64-unknown-linux-musl.tar.gz",
                            aarch64 = "https://github.com/zeroclaw-labs/zeroclaw/releases/download/${tag}/zeroclaw-aarch64-unknown-linux-musl.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/zeroclaw-labs/zeroclaw/releases/download/${tag}/zeroclaw-x86_64-apple-darwin.tar.gz",
                            aarch64 = "https://github.com/zeroclaw-labs/zeroclaw/releases/download/${tag}/zeroclaw-aarch64-apple-darwin.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/zeroclaw-labs/zeroclaw/releases/download/${tag}/zeroclaw-x86_64-pc-windows-msvc.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/zeroclaw-labs/zeroclaw/releases/download/v${version}/zeroclaw-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "0.9.0" },
            ["0.9.0"] = {
                sha256 = {
                    x86_64 = "8b9bc6735946158a8effbaa3c130efd8d4c1c983504cf20f08bb745af3544fd0",
                    aarch64 = "bcc8363bb132dd2b3ebe6bfd123f4b1735c2d42323d505444d5025168b5dc748",
                },
            },
        },
        macosx = {
            source = "https://github.com/zeroclaw-labs/zeroclaw/releases/download/v${version}/zeroclaw-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "0.9.0" },
            ["0.9.0"] = {
                sha256 = {
                    x86_64 = "9cccccf646d03da29557a47184223b8b790a2422aef55a522c7319a261b1cef7",
                    aarch64 = "c6f15e56babdb84935135551b4562b3f2c4ef20149fab3d8ab571c4cb3ae8422",
                },
            },
        },
        windows = {
            source = "https://github.com/zeroclaw-labs/zeroclaw/releases/download/v${version}/zeroclaw-${arch}-pc-windows-msvc.zip",
            -- Upstream does not publish a Windows ARM64 CLI archive.
            ["latest"] = { ref = "0.9.0" },
            ["0.9.0"] = {
                sha256 = {
                    x86_64 = "f81fd10b8663c22b3f7c66e622f5f7249a2404a6973c32a5bd7f4af86a2afd6d",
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

local function executables()
    local suffix = os.getenv("OS") == "Windows_NT" and ".exe" or ""
    return { "zeroclaw" .. suffix, "zerocode" .. suffix, "zerorelay" .. suffix }
end

local function required_files()
    local files = executables()
    files[#files + 1] = "web/dist/index.html"
    return files
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    if os.getenv("OS") == "Windows_NT" then
        -- Flat ZIP: the shared helper pins Windows' ZIP-capable system tar.
        payload.unpack{}
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        if os.isfile(archive) then
            -- Extract only this archive, not its shared download directory.
            shell.exec({ "tar", "-xzf", archive, "-C", dir })
        else
            -- Clients may leave flat tar contents beside install_file.
            local parent = archive:match("^(.*)/[^/]+$") or "."
            for _, name in ipairs(executables()) do
                os.mv(parent .. "/" .. name, dir .. "/" .. name)
            end
            os.mv(parent .. "/web", dir .. "/web")
        end
        for _, name in ipairs(executables()) do
            shell.exec({ "chmod", "+x", dir .. "/" .. name })
        end
    end
    payload.require(required_files())
    return true
end

function config()
    xvm.add("zeroclaw", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("zeroclaw")
    return true
end
