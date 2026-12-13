package = {
    spec = "2",
    name = "skim",
    description = "A command-line fuzzy finder written in Rust",
    homepage = "https://github.com/skim-rs/skim",
    repo = "https://github.com/skim-rs/skim",
    licenses = { "MIT" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "cli", "search", "tools" },
    keywords = { "skim", "sk", "fuzzy", "finder" },
    programs = { "sk" },
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/skim-rs/skim/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/skim-rs/skim/releases/download/${tag}/skim-x86_64-unknown-linux-musl.tar.xz",
                        aarch64 = "https://github.com/skim-rs/skim/releases/download/${tag}/skim-aarch64-unknown-linux-musl.tar.xz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/skim-rs/skim/releases/download/${tag}/skim-x86_64-apple-darwin.tar.xz",
                        aarch64 = "https://github.com/skim-rs/skim/releases/download/${tag}/skim-aarch64-apple-darwin.tar.xz",
                    },
                    windows = {
                        x86_64 = "https://github.com/skim-rs/skim/releases/download/${tag}/skim-x86_64-pc-windows-msvc.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/skim-rs/skim/releases/download/v${version}/skim-${arch}-unknown-linux-musl.tar.xz",
            ["latest"] = { ref = "5.9.0" },
            ["5.9.0"] = { sha256 = {
                x86_64 = "de1ab4c6a0e53e3ed7850048ddd622b830b5aee2dc8ad8f0925f1fbf79e01eef",
                aarch64 = "651fa4314223e3c32478f32cab22cf046943c6852caa220c73f211f785bc257a",
            } },
        },
        macosx = {
            source = "https://github.com/skim-rs/skim/releases/download/v${version}/skim-${arch}-apple-darwin.tar.xz",
            ["latest"] = { ref = "5.9.0" },
            ["5.9.0"] = { sha256 = {
                x86_64 = "71832e5264f15a617991061232c09eaa85a6c9afe49cbf09848ba5a07d8438d8",
                aarch64 = "9fe50c046ca23def3fb6b6d01cf60cc2c4aa24752936f5745899c61c324b6b26",
            } },
        },
        windows = {
            source = "https://github.com/skim-rs/skim/releases/download/v${version}/skim-${arch}-pc-windows-msvc.zip",
            ["latest"] = { ref = "5.9.0" },
            ["5.9.0"] = { sha256 = {
                x86_64 = "12ffcb2568b070d3337aeb00c9eafb84fab63b76f00dc709ab9e0079ee1e1e27",
            } },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    return {
        pkginfo.platform() == "windows" and "sk.exe" or "sk",
        "LICENSE", "README.md", "CHANGELOG.md",
        "man/man1/sk.1", "man/man1/sk-tmux.1",
        "shell/LICENSE", "shell/README.md", "shell/version.txt",
        "shell/completion.bash", "shell/completion.fish",
        "shell/completion.nu", "shell/completion.zsh",
        "shell/key-bindings.bash", "shell/key-bindings.fish", "shell/key-bindings.zsh",
    }
end

function installed()
    return payload.present(required_files())
end

function install()
    -- POSIX archives have a target-named root; the Windows zip is flat.
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/"):match("([^/]+)$")
    payload.unpack { extracted = archive:gsub("%.tar%.xz$", ""):gsub("%.zip$", "") }
    payload.require(required_files())
    return true
end

function config()
    xvm.add("sk", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("sk")
    return true
end
