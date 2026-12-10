-- Install the upstream CLI and its companion shim without bootstrapping tools
-- or changing the user's proto home, shell profiles, or environment.
package = {
    spec = "2",
    name = "proto",
    description = "A pluggable multi-language version manager",
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "development" },
    keywords = { "version-manager", "toolchain", "moonrepo" },
    licenses = { "MIT" },
    repo = "https://github.com/moonrepo/proto",
    homepage = "https://moonrepo.dev/proto",
    xvm_enable = true,
    ci = { mirror = true },
    programs = { "proto" },
    extensions = {
        autoupdate = {
            source = "https://github.com/moonrepo/proto/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/moonrepo/proto/releases/download/${tag}/proto_cli-x86_64-unknown-linux-musl.tar.xz",
                        aarch64 = "https://github.com/moonrepo/proto/releases/download/${tag}/proto_cli-aarch64-unknown-linux-musl.tar.xz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/moonrepo/proto/releases/download/${tag}/proto_cli-x86_64-apple-darwin.tar.xz",
                        aarch64 = "https://github.com/moonrepo/proto/releases/download/${tag}/proto_cli-aarch64-apple-darwin.tar.xz",
                    },
                    windows = {
                        x86_64 = "https://github.com/moonrepo/proto/releases/download/${tag}/proto_cli-x86_64-pc-windows-msvc.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/moonrepo/proto/releases/download/v${version}/proto_cli-${arch}-unknown-linux-musl.tar.xz",
            ["latest"] = { ref = "0.64.2" },
            ["0.64.2"] = {
                sha256 = {
                    x86_64 = "e3a6b117fa93edb7860ed837fa0a1d27b9365db76e0662a7725741b87805f17a",
                    aarch64 = "59bcb2c3c057754bfaad4669238e83a624f467ca26bddb91bdf91339dc4fc7f9",
                },
            },
        },
        macosx = {
            source = "https://github.com/moonrepo/proto/releases/download/v${version}/proto_cli-${arch}-apple-darwin.tar.xz",
            ["latest"] = { ref = "0.64.2" },
            ["0.64.2"] = {
                sha256 = {
                    x86_64 = "9d4671d1c91ffa166cf071388470e749b3176575ba461feaf9b2242cc231fe13",
                    aarch64 = "5bbcae319320c61aecf4a3a2f448b30e86b239ba4bca256677262048846e1fab",
                },
            },
        },
        windows = {
            archs = { "x86_64" },
            source = "https://github.com/moonrepo/proto/releases/download/v${version}/proto_cli-${arch}-pc-windows-msvc.zip",
            ["latest"] = { ref = "0.64.2" },
            ["0.64.2"] = {
                sha256 = {
                    x86_64 = "aa0e748770db9765c2d8a998dbbc53c6251b8e38ff31a1780c9ba9963f3bacec",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    local ext = pkginfo.platform() == "windows" and ".exe" or ""
    return { "proto" .. ext, "proto-shim" .. ext, "LICENSE" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local stem = archive:match("([^/]+)%.tar%.xz$")
    -- POSIX tarballs have a target-named root; the Windows zip is flat.
    payload.unpack{ extracted = stem }
    payload.require(required_files())
    return true
end

function config()
    -- proto-shim is an internal companion, not a standalone user command.
    xvm.add("proto", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("proto")
    return true
end
