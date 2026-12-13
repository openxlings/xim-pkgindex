-- Official flat archives contain only pixi / pixi.exe. Both Linux targets are
-- static musl ELF; both Windows targets import only Windows system DLLs.
-- Install the archive, not upstream's profile-modifying install.sh/install.ps1.
package = {
    spec = "2",
    name = "pixi",
    description = "Fast cross-platform package and environment manager for reproducible workspaces",
    homepage = "https://pixi.sh",
    authors = {"prefix.dev contributors"},
    licenses = {"BSD-3-Clause"},
    repo = "https://github.com/prefix-dev/pixi",
    docs = "https://pixi.sh/latest/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"package-manager", "development", "tools"},
    keywords = {"pixi", "conda", "python", "environment", "workspace"},
    programs = {"pixi"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/prefix-dev/pixi/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/prefix-dev/pixi/releases/download/${tag}/pixi-x86_64-unknown-linux-musl.tar.gz",
                            aarch64 = "https://github.com/prefix-dev/pixi/releases/download/${tag}/pixi-aarch64-unknown-linux-musl.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/prefix-dev/pixi/releases/download/${tag}/pixi-x86_64-apple-darwin.tar.gz",
                            aarch64 = "https://github.com/prefix-dev/pixi/releases/download/${tag}/pixi-aarch64-apple-darwin.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/prefix-dev/pixi/releases/download/${tag}/pixi-x86_64-pc-windows-msvc.zip",
                            aarch64 = "https://github.com/prefix-dev/pixi/releases/download/${tag}/pixi-aarch64-pc-windows-msvc.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/prefix-dev/pixi/releases/download/v${version}/pixi-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "0.86.0" },
            ["0.85.0"] = {
                sha256 = {
                    x86_64 = "e3c34f16cb634d5f20ffd4aa60a2844b3cacbdb16b0566c2dfe1d89619f13cab",
                    aarch64 = "053b714663e5721d1362290279d66df98d3389f07cc4bb2782a9afa5a94d7ab3",
                },
            },
            ["0.86.0"] = {
                x86_64 = {
                    url = "https://github.com/prefix-dev/pixi/releases/download/v0.86.0/pixi-x86_64-unknown-linux-musl.tar.gz",
                    sha256 = "2cc953162d7e5d2023d2063743c7c7a1a1f3230d603e25203943246309803479",
                },
                aarch64 = {
                    url = "https://github.com/prefix-dev/pixi/releases/download/v0.86.0/pixi-aarch64-unknown-linux-musl.tar.gz",
                    sha256 = "48e8d872a91128a0340cab0a3daa0318fc725196a243b1405ce1c3be77b49325",
                },
            },
        },
        macosx = {
            source = "https://github.com/prefix-dev/pixi/releases/download/v${version}/pixi-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "0.86.0" },
            ["0.85.0"] = {
                sha256 = {
                    x86_64 = "d78ce449bb263c810d44592357557940cec9841945edb0b00f73dcd0207e376f",
                    aarch64 = "99f893da09dda63ec038d4476f01c8f735b276781c6862bdd4415b9e944f4675",
                },
            },
            ["0.86.0"] = {
                x86_64 = {
                    url = "https://github.com/prefix-dev/pixi/releases/download/v0.86.0/pixi-x86_64-apple-darwin.tar.gz",
                    sha256 = "0783094b1e62459077cc4734f967a1e78c6a9bb9591662d92b32d66b889f1bc6",
                },
                aarch64 = {
                    url = "https://github.com/prefix-dev/pixi/releases/download/v0.86.0/pixi-aarch64-apple-darwin.tar.gz",
                    sha256 = "ea7b162dc8be92d8d7aa104cf8e4a8f53864535dc4c06f9c00d8ae302012414f",
                },
            },
        },
        windows = {
            source = "https://github.com/prefix-dev/pixi/releases/download/v${version}/pixi-${arch}-pc-windows-msvc.zip",
            ["latest"] = { ref = "0.86.0" },
            ["0.85.0"] = {
                sha256 = {
                    x86_64 = "a34af155965345ed9a6f123125bc3b482973956bcbbe0a2451798a4ba72d307b",
                    aarch64 = "4e693484d765b91b8def80d7cf3da4d312f1ad7316257813b972ca5ddc563977",
                },
            },
            ["0.86.0"] = {
                x86_64 = {
                    url = "https://github.com/prefix-dev/pixi/releases/download/v0.86.0/pixi-x86_64-pc-windows-msvc.zip",
                    sha256 = "55da369cbc62518294ac73b182edf7f80ac55d9742e87a90ea6166572d61770c",
                },
                aarch64 = {
                    url = "https://github.com/prefix-dev/pixi/releases/download/v0.86.0/pixi-aarch64-pc-windows-msvc.zip",
                    sha256 = "0c8547dc7f25fab94e755a0f61274d620a8f93f6bf208636d65310a136bdcd40",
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
    return payload.present({ "pixi" }) or payload.present({ "pixi.exe" })
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then error("pixi: install_file is empty") end
    local dir = pkginfo.install_dir()
    local is_win = archive:match("%.zip$") ~= nil
    if is_win then
        payload.unpack{}
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({ "tar", "-xzf", archive, "-C", dir })
        shell.exec({ "chmod", "+x", dir .. "/pixi" })
    end
    payload.require({ is_win and "pixi.exe" or "pixi" })
    return true
end

function config()
    xvm.add("pixi", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("pixi")
    return true
end
