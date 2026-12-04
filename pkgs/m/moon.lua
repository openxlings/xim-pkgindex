-- Official release archives; Linux uses the self-contained musl builds.
-- Windows ARM64 is omitted because upstream publishes no native artifact.
package = {
    spec = "2",
    name = "moon",
    description = "A task runner and build system for monorepos",
    type = "package",
    authors = { "moonrepo" },
    licenses = { "MIT" },
    repo = "https://github.com/moonrepo/moon",
    homepage = "https://moonrepo.dev/moon",
    docs = "https://moonrepo.dev/docs",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "development", "tools" },
    keywords = { "monorepo", "task-runner", "build-system" },
    programs = { "moon", "moonx" },
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/moonrepo/moon/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/moonrepo/moon/releases/download/${tag}/moon_cli-x86_64-unknown-linux-musl.tar.xz",
                            aarch64 = "https://github.com/moonrepo/moon/releases/download/${tag}/moon_cli-aarch64-unknown-linux-musl.tar.xz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/moonrepo/moon/releases/download/${tag}/moon_cli-x86_64-apple-darwin.tar.xz",
                            aarch64 = "https://github.com/moonrepo/moon/releases/download/${tag}/moon_cli-aarch64-apple-darwin.tar.xz",
                        },
                        windows = {
                            x86_64 = "https://github.com/moonrepo/moon/releases/download/${tag}/moon_cli-x86_64-pc-windows-msvc.zip",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/moonrepo/moon/releases/download/v${version}/moon_cli-${arch}-unknown-linux-musl.tar.xz",
            ["latest"] = { ref = "2.6.8" },
            ["2.6.8"] = {
                sha256 = {
                    x86_64 = "e606736281dad8d9c554fdde2375d317bf1ced9e8c1a77d46fd6e6adecb4894d",
                    aarch64 = "940dae38cff9bb2027f8366d076268ba282dd87dca1808a492c6133a665feebe",
                },
            },
        },
        macosx = {
            source = "https://github.com/moonrepo/moon/releases/download/v${version}/moon_cli-${arch}-apple-darwin.tar.xz",
            ["latest"] = { ref = "2.6.8" },
            ["2.6.8"] = {
                sha256 = {
                    x86_64 = "d0d7531eb90278871cd055336d21c74ee17084e223c991d977f086b951709049",
                    aarch64 = "a0d48a17049c6f0be5d74f5613fae4d4bf6b19140b7b79b401ffdd6e56612573",
                },
            },
        },
        windows = {
            source = "https://github.com/moonrepo/moon/releases/download/v${version}/moon_cli-${arch}-pc-windows-msvc.zip",
            ["latest"] = { ref = "2.6.8" },
            ["2.6.8"] = {
                sha256 = {
                    x86_64 = "c87ad35ada4c04a78c2e1c882cc80c43d206dfd3f3bdbd97f70d2f26e197b548",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    local suffix = tostring(pkginfo.install_file()):match("%.zip$") and ".exe" or ""
    return { "moon" .. suffix, "moonx" .. suffix, "LICENSE", "README.md", "CHANGELOG.md" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local extracted = archive:match("([^/]+)%.tar%.xz$")
    payload.unpack({ extracted = extracted })
    return payload.require(required_files())
end

function config()
    xvm.add("moon")
    xvm.add("moonx")
    return true
end

function uninstall()
    xvm.remove("moon")
    xvm.remove("moonx")
    return true
end
