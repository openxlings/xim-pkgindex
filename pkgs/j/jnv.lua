-- Official cargo-dist v0.7.1 archives, verified against SHA256 sidecars and
-- sha256.sum. POSIX archives have one target-named root; Windows ZIP is flat.
-- x86_64 Linux is static musl; ARM64 GNU needs glibc >=2.34 and libgcc_s.
-- Dependencies are per-platform, so the ARM64 providers also install on x86_64.
-- jaq is embedded: neither jq nor host clipboard libraries are required.
package = {
    spec = "2",
    name = "jnv",
    description = "Interactive JSON navigator and jq-compatible filter editor",
    homepage = "https://github.com/ynqa/jnv",
    authors = {"ynqa"},
    licenses = {"MIT"},
    repo = "https://github.com/ynqa/jnv",
    docs = "https://github.com/ynqa/jnv#usage",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "tools"},
    keywords = {"json", "jq", "viewer", "filter"},
    programs = {"jnv"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/ynqa/jnv/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/ynqa/jnv/releases/download/${tag}/jnv-x86_64-unknown-linux-musl.tar.xz",
                            aarch64 = "https://github.com/ynqa/jnv/releases/download/${tag}/jnv-aarch64-unknown-linux-gnu.tar.xz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/ynqa/jnv/releases/download/${tag}/jnv-x86_64-apple-darwin.tar.xz",
                            aarch64 = "https://github.com/ynqa/jnv/releases/download/${tag}/jnv-aarch64-apple-darwin.tar.xz",
                        },
                        windows = {
                            x86_64 = "https://github.com/ynqa/jnv/releases/download/${tag}/jnv-x86_64-pc-windows-msvc.zip",
                        },
                    },
                    required = true,
                },
            },
            verify = "sha256-sidecar",
        },
    },
    xpm = {
        linux = {
            deps = {
                runtime = {"xim:glibc@>=2.39", "xim:gcc-runtime@>=15.1.0"},
            },
            ["latest"] = { ref = "0.7.1" },
            ["0.7.1"] = {
                x86_64 = {
                    url = "https://github.com/ynqa/jnv/releases/download/v0.7.1/jnv-x86_64-unknown-linux-musl.tar.xz",
                    sha256 = "43bc90e8875f10790e2e69adba5dcc48cff393d0ebc59b9947449feb349b42e8",
                },
                aarch64 = {
                    url = "https://github.com/ynqa/jnv/releases/download/v0.7.1/jnv-aarch64-unknown-linux-gnu.tar.xz",
                    sha256 = "88b1a1f5cbc703d2f45fec6b8b4a8f9c35e9969c84565c00d27cc84baa0c0da8",
                },
                revision = 1,
            },
        },
        macosx = {
            ["latest"] = { ref = "0.7.1" },
            ["0.7.1"] = {
                x86_64 = {
                    url = "https://github.com/ynqa/jnv/releases/download/v0.7.1/jnv-x86_64-apple-darwin.tar.xz",
                    sha256 = "3bb29e5267a8925da4c19b3b3f31a8c35b19c2703bf292d71ea5e51f2defc3d6",
                },
                aarch64 = {
                    url = "https://github.com/ynqa/jnv/releases/download/v0.7.1/jnv-aarch64-apple-darwin.tar.xz",
                    sha256 = "a66dc820dee8d035108e493efcfba1c92ad313d2b148b359349612c8b966fb41",
                },
                revision = 1,
            },
        },
        windows = {
            ["latest"] = { ref = "0.7.1" },
            ["0.7.1"] = {
                x86_64 = {
                    url = "https://github.com/ynqa/jnv/releases/download/v0.7.1/jnv-x86_64-pc-windows-msvc.zip",
                    sha256 = "f76a635add18586c9473329fb37d2dca831b80d8062dccb4683f69a3bb3de5e6",
                },
                revision = 1,
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.selfcontain")

local function executable()
    return os.getenv("OS") == "Windows_NT" and "jnv.exe" or "jnv"
end

local function required_files()
    return {"bin/" .. executable(), "LICENSE", "README.md"}
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local stem = archive:match("([^/]+)$"):gsub("%.tar%.xz$", ""):gsub("%.zip$", "")
    payload.unpack({ extracted = stem })
    local dir = pkginfo.install_dir()
    fs.mkdir_p(dir .. "/bin")
    os.mv(dir .. "/" .. executable(), dir .. "/bin/" .. executable())
    payload.require(required_files())
    if archive:find("-unknown-linux-gnu", 1, true) then
        if type(selfcontain.seal) ~= "function" or not selfcontain.seal(dir, {"bin"}) then
            error("jnv: runtime sealing is unavailable; run xlings self update")
        end
    end
    return true
end

function config()
    xvm.add("jnv", { bindir = pkginfo.install_dir() .. "/bin" })
    return true
end

function uninstall()
    xvm.remove("jnv")
    return true
end
