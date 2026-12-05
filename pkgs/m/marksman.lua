-- Upstream date tag 2026-02-08 is indexed as 2026.02.08; URLs retain the tag.
-- The musl assets are dynamically linked, not standalone. Use the glibc builds
-- with declared runtimes instead. macOS ships one x86_64/arm64 universal binary.
package = {
    spec = "2",
    name = "marksman",
    description = "Markdown language server with completion, navigation and references",
    homepage = "https://github.com/artempyanykh/marksman",
    repo = "https://github.com/artempyanykh/marksman",
    docs = "https://github.com/artempyanykh/marksman/blob/main/docs/features.md",
    authors = { "Artem Pyanykh" },
    licenses = { "MIT" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "editor" },
    keywords = { "markdown", "lsp", "language-server" },
    programs = { "marksman" },
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/artempyanykh/marksman/releases",
            tag = "${version:dash}",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/artempyanykh/marksman/releases/download/${tag}/marksman-linux-x64",
                        aarch64 = "https://github.com/artempyanykh/marksman/releases/download/${tag}/marksman-linux-arm64",
                    },
                    macosx = {
                        x86_64 = "https://github.com/artempyanykh/marksman/releases/download/${tag}/marksman-macos",
                        aarch64 = "https://github.com/artempyanykh/marksman/releases/download/${tag}/marksman-macos",
                    },
                    windows = {
                        x86_64 = "https://github.com/artempyanykh/marksman/releases/download/${tag}/marksman.exe",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            -- NativeAOT also dlopens ICU when initializing globalization.
            deps = { runtime = { "xim:glibc@>=2.17", "xim:gcc-runtime", "xim:icu@78.3" } },
            ["latest"] = { ref = "2026.02.08" },
            ["2026.02.08"] = {
                x86_64 = {
                    url = "https://github.com/artempyanykh/marksman/releases/download/2026-02-08/marksman-linux-x64",
                    sha256 = "be5098e8213219269c47fc0d916a66fa31ce0602ec967475c722260aabf26087",
                },
                aarch64 = {
                    url = "https://github.com/artempyanykh/marksman/releases/download/2026-02-08/marksman-linux-arm64",
                    sha256 = "db8e124527f7f8048e3e6c91821b9c52ef173d92c01e47d221bf1337afd962fb",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "2026.02.08" },
            ["2026.02.08"] = {
                url = "https://github.com/artempyanykh/marksman/releases/download/2026-02-08/marksman-macos",
                sha256 = {
                    x86_64 = "6a801c17b5ac0dba69787c5282b3b3bd416e66c96253fae098d311c6bbd1833b",
                    aarch64 = "6a801c17b5ac0dba69787c5282b3b3bd416e66c96253fae098d311c6bbd1833b",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "2026.02.08" },
            ["2026.02.08"] = {
                x86_64 = {
                    url = "https://github.com/artempyanykh/marksman/releases/download/2026-02-08/marksman.exe",
                    sha256 = "a6d05beb08ebe41b0a9f09c98a438540421436fa5531424c22e0bb1d22529705",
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
    return payload.present { "marksman" } or payload.present { "marksman.exe" }
end

function install()
    local source = pkginfo.install_file()
    local windows = source:lower():match("%.exe$") ~= nil
    local exe = windows and "marksman.exe" or "marksman"
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(source, dir .. "/" .. exe)
    if not windows then shell.exec { "chmod", "+x", dir .. "/" .. exe } end
    return payload.require { exe }
end

function config()
    xvm.add("marksman", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("marksman")
    return true
end
