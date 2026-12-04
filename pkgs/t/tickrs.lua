-- Official v0.15.0 flat archives; SHA256s match GitHub release asset digests.
-- Linux GNU binaries need glibc (x64 up to GLIBC_2.38), libgcc_s, and
-- (x64 only) libz. Windows imports VCRUNTIME140.dll, deployed app-locally.
-- Upstream has no macOS/Windows ARM64 release; do not infer those resources.
package = {
    spec = "2",
    name = "tickrs",
    description = "Realtime stock ticker data and interactive charts in your terminal",
    homepage = "https://github.com/tarkah/tickrs",
    repo = "https://github.com/tarkah/tickrs",
    docs = "https://github.com/tarkah/tickrs/wiki",
    authors = {"tarkah"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "cli"},
    keywords = {"stocks", "finance", "ticker", "tui"},
    programs = {"tickrs"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/tarkah/tickrs/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/tarkah/tickrs/releases/download/${tag}/tickrs-${tag}-x86_64-unknown-linux-gnu.tar.gz",
                        aarch64 = "https://github.com/tarkah/tickrs/releases/download/${tag}/tickrs-${tag}-aarch64-unknown-linux-gnu.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/tarkah/tickrs/releases/download/${tag}/tickrs-${tag}-x86_64-apple-darwin.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/tarkah/tickrs/releases/download/${tag}/tickrs-${tag}-x86_64-pc-windows-msvc.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/tarkah/tickrs/releases/download/v${version}/tickrs-v${version}-${arch}-unknown-linux-gnu.tar.gz",
            deps = { runtime = {"xim:glibc@>=2.39", "xim:gcc-runtime", "xim:zlib"} },
            ["latest"] = { ref = "0.15.0" },
            ["0.15.0"] = { sha256 = {
                x86_64 = "99456e9e2ab6054737d2d087d873e424aae3c632d034d1e1c1c3b987791c27cc",
                aarch64 = "8fd7ff37acfd204853ecd4fe3670687dcadcb2f3e8c99c24feac5f7f964d83ea",
            } },
        },
        macosx = {
            source = "https://github.com/tarkah/tickrs/releases/download/v${version}/tickrs-v${version}-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "0.15.0" },
            ["0.15.0"] = { sha256 = {
                x86_64 = "7448e4fa290ffebc93fdddf6745965d4bc37fd9b00d26eedf31c86c84b88c3fb",
            } },
        },
        windows = {
            source = "https://github.com/tarkah/tickrs/releases/download/v${version}/tickrs-v${version}-${arch}-pc-windows-msvc.zip",
            deps = { runtime = {"xim:vcruntime"} },
            ["latest"] = { ref = "0.15.0" },
            ["0.15.0"] = { sha256 = {
                x86_64 = "6651a76be169f5f1a7cbe932ed364add2af28af671b71d56f907bb5fffa4b3a8",
            } },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    local files = {"LICENSE", "README.md", "CHANGELOG.md", "assets/demo.gif"}
    if archive:lower():match("%.zip$") then
        payload.unpack{}
        files[#files + 1] = "tickrs.exe"
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                           "tickrs: xim:vcruntime payload is missing")
        local runtime_files = fs.files(crt .. "/bin")
        assert(#runtime_files > 0, "tickrs: xim:vcruntime inventory is empty")
        for _, src in ipairs(runtime_files) do
            local name = assert(src:gsub("\\", "/"):match("([^/]+)$"))
            os.cp(src, dir .. "/" .. name)
            files[#files + 1] = name
        end
        files[#files + 1] = "vcruntime140.dll"
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({"tar", "-xzf", archive, "-C", dir})
        shell.exec({"chmod", "+x", dir .. "/tickrs"})
        files[#files + 1] = "tickrs"
    end
    return payload.require(files)
end

function config()
    xvm.add("tickrs", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("tickrs")
    return true
end
