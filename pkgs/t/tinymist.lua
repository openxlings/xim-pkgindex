-- Official v0.15.12 archives, verified against downloaded bytes, upstream
-- .sha256 sidecars and GitHub asset digests. POSIX tarballs contain one
-- target-named directory; Windows zips contain only tinymist.exe.
-- Linux musl executables have no PT_INTERP or DT_NEEDED dependencies.
package = {
    spec = "2",
    name = "tinymist",
    description = "An integrated Typst language server with document compilation, linting and preview tools",
    type = "package",
    homepage = "https://myriad-dreamin.github.io/tinymist/",
    repo = "https://github.com/Myriad-Dreamin/tinymist",
    docs = "https://myriad-dreamin.github.io/tinymist/",
    licenses = {"Apache-2.0"},
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"development", "tools"},
    keywords = {"typst", "lsp", "language-server", "pdf"},
    programs = {"tinymist"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/Myriad-Dreamin/tinymist/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/Myriad-Dreamin/tinymist/releases/download/${tag}/tinymist-x86_64-unknown-linux-musl.tar.gz",
                        aarch64 = "https://github.com/Myriad-Dreamin/tinymist/releases/download/${tag}/tinymist-aarch64-unknown-linux-musl.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/Myriad-Dreamin/tinymist/releases/download/${tag}/tinymist-x86_64-apple-darwin.tar.gz",
                        aarch64 = "https://github.com/Myriad-Dreamin/tinymist/releases/download/${tag}/tinymist-aarch64-apple-darwin.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/Myriad-Dreamin/tinymist/releases/download/${tag}/tinymist-x86_64-pc-windows-msvc.zip",
                        aarch64 = "https://github.com/Myriad-Dreamin/tinymist/releases/download/${tag}/tinymist-aarch64-pc-windows-msvc.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/Myriad-Dreamin/tinymist/releases/download/v${version}/tinymist-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "0.15.14" },
            ["0.15.12"] = {
                sha256 = {
                    x86_64 = "bb9c73151dd16864f5bb2c426aa990de424985969bea54b5c4a7d5373cedcab2",
                    aarch64 = "9dfdd715cfa3e6636ba8e59df445bdbc70a45cdb6710d0ff3d61c4a948912db6",
                },
            },
            ["0.15.14"] = {
                x86_64 = {
                    url = "https://github.com/Myriad-Dreamin/tinymist/releases/download/v0.15.14/tinymist-x86_64-unknown-linux-musl.tar.gz",
                    sha256 = "425ec02e3371a0f5d8368fb27d50e7db17d0c7d7f5f9f98821cc55fd5440c4ea",
                },
                aarch64 = {
                    url = "https://github.com/Myriad-Dreamin/tinymist/releases/download/v0.15.14/tinymist-aarch64-unknown-linux-musl.tar.gz",
                    sha256 = "4d0b806547def476391d5a67c0db7ffb52ed1e02e3078ff957981886f3f0e1d9",
                },
            },
        },
        macosx = {
            source = "https://github.com/Myriad-Dreamin/tinymist/releases/download/v${version}/tinymist-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "0.15.14" },
            ["0.15.12"] = {
                sha256 = {
                    x86_64 = "557a9febd4320b190970ca37b8536e3789c853dcf4b435828c355b3fdb967e9d",
                    aarch64 = "5f77362580b0bfc8a31b47718dfe3f426ce854d59f04030ade398f1926167b06",
                },
            },
            ["0.15.14"] = {
                x86_64 = {
                    url = "https://github.com/Myriad-Dreamin/tinymist/releases/download/v0.15.14/tinymist-x86_64-apple-darwin.tar.gz",
                    sha256 = "d95aa2621b6b4f5493a22cbfa901a4d3cc1ca225d80e511fe263fa184f57e68d",
                },
                aarch64 = {
                    url = "https://github.com/Myriad-Dreamin/tinymist/releases/download/v0.15.14/tinymist-aarch64-apple-darwin.tar.gz",
                    sha256 = "2fb28a4d3e31e0e5502cb9243561a94f594bfbd6a3caeed0ead71d2fbbc41669",
                },
            },
        },
        windows = {
            source = "https://github.com/Myriad-Dreamin/tinymist/releases/download/v${version}/tinymist-${arch}-pc-windows-msvc.zip",
            ["latest"] = { ref = "0.15.14" },
            ["0.15.12"] = {
                sha256 = {
                    x86_64 = "7dfa68a764363bf825871c7d0ea302b6590a33b5b3ae43585e34d04296e987b1",
                    aarch64 = "c97b019b99be096000352975fff5ac5e7d6c58c31b63af3712091768f9dec455",
                },
            },
            ["0.15.14"] = {
                x86_64 = {
                    url = "https://github.com/Myriad-Dreamin/tinymist/releases/download/v0.15.14/tinymist-x86_64-pc-windows-msvc.zip",
                    sha256 = "be57e4a5776ebebc231e9562f67454bf65f77633f5c29951e9c4dba9a83a99d1",
                },
                aarch64 = {
                    url = "https://github.com/Myriad-Dreamin/tinymist/releases/download/v0.15.14/tinymist-aarch64-pc-windows-msvc.zip",
                    sha256 = "eea7e49a9f1fbfd2026b4da87a097e9d605afa49adf68b694553e15a92f87c41",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.libxpkg.fs")
import("xim.pkgindex.payload")

function installed()
    return payload.present({"tinymist"}) or payload.present({"tinymist.exe"})
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local is_windows = archive:match("%.zip$") ~= nil
    if is_windows then
        payload.unpack{}
    else
        local root = archive:match("([^/]+)%.tar%.gz$")
        assert(root, "tinymist: expected an official .tar.gz archive")
        payload.unpack{extracted = root}
        fs.chmod(pkginfo.install_dir() .. "/tinymist", "+x")
    end
    payload.require({is_windows and "tinymist.exe" or "tinymist"})
    return true
end

function config()
    -- Do not claim typst: it belongs to the separate typst package.
    xvm.add("tinymist", {bindir = pkginfo.install_dir()})
    return true
end

function uninstall()
    xvm.remove("tinymist")
    return true
end
