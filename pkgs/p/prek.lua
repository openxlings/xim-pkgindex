-- Install the standalone CLI only; repository hooks remain an explicit `prek install` action.
-- Windows x64 needs VCRUNTIME140.dll beside the CLI; ARM64 is omitted until
-- xim:vcruntime provides a verified ARM64 runtime.
package = {
    spec = "2",
    name = "prek",
    description = "A faster, Rust-based alternative to pre-commit",
    homepage = "https://prek.j178.dev/",
    repo = "https://github.com/j178/prek",
    docs = "https://prek.j178.dev/",
    authors = { "j178" },
    licenses = { "MIT" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "git" },
    keywords = { "pre-commit", "hooks", "git", "rust" },
    programs = { "prek" },
    xvm_enable = true,
    xpm = {
        linux = {
            source = "https://github.com/j178/prek/releases/download/v${version}/prek-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "0.6.0" },
            ["0.6.0"] = {
                sha256 = {
                    x86_64 = "a36fc9f902deb1498a72075e37e074ee27139a9a40fc57dc4b308546fb5267e8",
                    aarch64 = "a9cb4fc96bc37ac07a3b6386bf17355218ba9496626b4e40d5d9b71e3ef20258",
                },
            },
        },
        macosx = {
            source = "https://github.com/j178/prek/releases/download/v${version}/prek-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "0.6.0" },
            ["0.6.0"] = {
                sha256 = {
                    x86_64 = "7c663dd147be194de1655a4c8090d0c27a2862ff4eaea69d3b9c323e5f07eb76",
                    aarch64 = "98c73ff610694fa979cce21e6d388f784109524644a6ba3f939dd7e20972d81f",
                },
            },
        },
        windows = {
            deps = { runtime = { "xim:vcruntime" } },
            source = "https://github.com/j178/prek/releases/download/v${version}/prek-${arch}-pc-windows-msvc.zip",
            ["latest"] = { ref = "0.6.0" },
            ["0.6.0"] = {
                sha256 = {
                    x86_64 = "185e983e212a567a0dba11a1dbca10a8b8d7ac007c7bd344a2d2448fb3240ba4",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    if tostring(pkginfo.install_file()):match("%.zip$") then
        return { "prek.exe", "vcruntime140.dll" }
    end
    return { "prek" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local extracted = archive:match("([^/]+)%.tar%.gz$")
    payload.unpack{ extracted = extracted }
    if archive:match("%.zip$") then
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                           "prek: xim:vcruntime payload directory is missing")
        os.cp(crt .. "/bin/vcruntime140.dll", pkginfo.install_dir())
    end
    payload.require(required_files())
    return true
end

function config()
    xvm.add("prek", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("prek")
    return true
end
