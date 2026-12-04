-- tlrc v1.13.1 official GitHub release archives; hashes below are the
-- release asset digests. The archives are flat and contain `tldr`/`tldr.exe`.
-- Register that upstream CLI as `tlrc` so it does not replace tealdeer's
-- existing `tldr` command. Linux uses the static musl builds. Windows x86_64
-- needs the app-local Microsoft CRT; ARM64 is omitted because the index has no
-- ARM64 CRT provider yet.
package = {
    spec = "2",
    name = "tlrc",
    description = "A fast tldr client written in Rust",
    homepage = "https://github.com/tldr-pages/tlrc",
    authors = {"tldr-pages contributors"},
    licenses = {"MIT"},
    repo = "https://github.com/tldr-pages/tlrc",
    docs = "https://github.com/tldr-pages/tlrc#readme",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "cli"},
    keywords = {"tlrc", "tldr", "documentation", "command examples"},
    programs = {"tlrc"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/tldr-pages/tlrc/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/tldr-pages/tlrc/releases/download/${tag}/tlrc-${tag}-x86_64-unknown-linux-musl.tar.gz",
                            aarch64 = "https://github.com/tldr-pages/tlrc/releases/download/${tag}/tlrc-${tag}-aarch64-unknown-linux-musl.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/tldr-pages/tlrc/releases/download/${tag}/tlrc-${tag}-x86_64-apple-darwin.tar.gz",
                            aarch64 = "https://github.com/tldr-pages/tlrc/releases/download/${tag}/tlrc-${tag}-aarch64-apple-darwin.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/tldr-pages/tlrc/releases/download/${tag}/tlrc-${tag}-x86_64-pc-windows-msvc.zip",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/tldr-pages/tlrc/releases/download/v${version}/tlrc-v${version}-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "1.13.1" },
            ["1.13.1"] = {
                sha256 = {
                    x86_64 = "e63b80e180b956ae2114c39d7fb10e607ffaa46b6d8c370d90868389a228584d",
                    aarch64 = "f2e52e567d22301ea926095eef97daefe2a60c2bea6222ecc27136a9c338e9f7",
                },
            },
        },
        macosx = {
            source = "https://github.com/tldr-pages/tlrc/releases/download/v${version}/tlrc-v${version}-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "1.13.1" },
            ["1.13.1"] = {
                sha256 = {
                    x86_64 = "2db4a3c772ae30243cd6bb4231cc43eff005d311618666af91e49662310b8e8b",
                    aarch64 = "7dd8c585da66c9977ecff5d50a93c4c77a946322668b7ab2e0082dd07d11eddf",
                },
            },
        },
        windows = {
            deps = { runtime = {"xim:vcruntime"} },
            source = "https://github.com/tldr-pages/tlrc/releases/download/v${version}/tlrc-v${version}-${arch}-pc-windows-msvc.zip",
            ["latest"] = { ref = "1.13.1" },
            ["1.13.1"] = {
                sha256 = {
                    x86_64 = "8b85477c935365008214be7a5fd319c56855175ff0c4e8cc2d01fa94accdd210",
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

local function required_files()
    local archive = tostring(pkginfo.install_file() or ""):lower()
    if archive:match("%.zip$") then
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                           "tlrc: xim:vcruntime payload directory is missing")
        local files = {"tlrc.exe"}
        local runtime_files = fs.files(crt .. "/bin")
        assert(#runtime_files > 0, "tlrc: xim:vcruntime file inventory is empty")
        for _, src in ipairs(runtime_files) do
            assert(os.isfile(src), "tlrc: runtime provider file is missing: " .. src)
            local name = assert(src:gsub("\\", "/"):match("([^/]+)$"))
            files[#files + 1] = name
        end
        return files, runtime_files
    end
    return {"tlrc"}
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    local dir = pkginfo.install_dir()
    local is_windows = archive:lower():match("%.zip$") ~= nil
    local upstream_exe = is_windows and "tldr.exe" or "tldr"
    local installed_exe = is_windows and "tlrc.exe" or "tlrc"

    if is_windows then
        payload.unpack{}
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({"tar", "-xzf", archive, "-C", dir})
    end

    os.mv(dir .. "/" .. upstream_exe, dir .. "/" .. installed_exe)
    local files, runtime_files = required_files()
    if is_windows then
        for i, src in ipairs(runtime_files) do
            os.cp(src, dir .. "/" .. files[i + 1])
        end
    else
        shell.exec({"chmod", "+x", dir .. "/" .. installed_exe})
    end
    return payload.require(files)
end

function config()
    xvm.add("tlrc", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("tlrc")
    return true
end
