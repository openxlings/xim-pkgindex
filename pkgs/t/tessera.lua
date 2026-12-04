-- Tessera is the upstream rename of WTF; these archives contain tessera only.
package = {
    spec = "2",
    name = "tessera",
    description = "The personal information dashboard for your terminal",
    homepage = "https://wtfutil.com",
    repo = "https://github.com/wtfutil/wtf",
    docs = "https://wtfutil.com/configuration/files/",
    licenses = {"MPL-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "tools"},
    keywords = {"tessera", "wtf", "dashboard", "terminal", "tui"},
    programs = {"tessera"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/wtfutil/wtf/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/wtfutil/wtf/releases/download/${tag}/tessera--${tag}--linux-amd64.tar.gz",
                        aarch64 = "https://github.com/wtfutil/wtf/releases/download/${tag}/tessera--${tag}--linux-arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/wtfutil/wtf/releases/download/${tag}/tessera--${tag}--macos-amd64.tar.gz",
                        aarch64 = "https://github.com/wtfutil/wtf/releases/download/${tag}/tessera--${tag}--macos-arm64.tar.gz",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            -- The amd64 ELF needs libc.so.6 through GLIBC_2.34; arm64 is static.
            deps = { build = { "xim:patchelf" }, runtime = { "xim:glibc@>=2.34" } },
            source = "https://github.com/wtfutil/wtf/releases/download/v${version}/tessera--v${version}--linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.51.1" },
            ["0.51.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "9d09dbf1e33d10d569b2e2c3bb560ceb28031f1fda930efea35dd95130497570",
                    aarch64 = "f81276856728a83742e98c282ad979ebfbe59fc37f06ee676a0332735f0fc9fe",
                },
            },
        },
        macosx = {
            source = "https://github.com/wtfutil/wtf/releases/download/v${version}/tessera--v${version}--macos-${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.51.1" },
            ["0.51.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "a6b6fb957a4210220c5c7677359e49512100b9dc60ded6eac66640e7beed751d",
                    aarch64 = "faef784e9dfab69509c4347d56ca987e3798d7b439f5275b7225fd9db3e7e956",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.elfpatch")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

function installed()
    return payload.present({"tessera", "LICENSE.md"})
end

function install()
    -- Official tarballs are flat, with no wrapper directory to move.
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))

    if archive:find("linux-", 1, true) then
        -- Go's amd64 ELF has a writable .dynamic segment. Adding an RPATH with
        -- the automatic relocation moves it into an RX LOAD and crashes glibc
        -- before main. It needs only libc.so.6, which the managed loader finds
        -- beside itself, so give it the managed interpreter without an RPATH.
        assert(type(elfpatch.skip) == "function"
            and type(elfpatch.set_interpreter) == "function",
            "tessera requires elfpatch interpreter control; run xlings self update")
        elfpatch.skip()
        if archive:find("linux-amd64", 1, true) then
            local exports = _RUNTIME and _RUNTIME.deps_exports
            assert(type(exports) == "table", "tessera: no resolved runtime exports")
            local loader
            for _, runtime in pairs(exports) do
                if type(runtime) == "table" and type(runtime.loader) == "string"
                    and runtime.loader ~= "" then
                    assert(not loader or loader == runtime.loader,
                        "tessera: ambiguous runtime loader")
                    loader = runtime.loader
                end
            end
            assert(loader and os.isfile(loader), "tessera: managed glibc loader is missing")
            local result = elfpatch.set_interpreter(dir .. "/tessera", loader)
            assert(type(result) == "table" and result.failed == 0 and result.patched == 1,
                "tessera: managed glibc interpreter could not be set")
        end
    end
    return payload.require({"tessera", "LICENSE.md"})
end

function config()
    xvm.add("tessera", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("tessera")
    return true
end
