-- Official v0.3.2 assets, SHA256 verified against GitHub release asset digests.
-- Linux musl builds are static (no DT_NEEDED). Windows publishes x86_64 only;
-- its double-hyphen archive and binsider-/ root are intentional upstream names.
package = {
    spec = "2",
    name = "binsider",
    description = "ELF binary analysis TUI with headers, symbols, strings and a hex editor",
    type = "package",
    licenses = {"MIT", "Apache-2.0"},
    repo = "https://github.com/orhun/binsider",
    homepage = "https://binsider.dev",
    docs = "https://binsider.dev/docs",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools"},
    keywords = {"elf", "binary", "analysis", "tui"},
    programs = {"binsider"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/orhun/binsider/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/orhun/binsider/releases/download/${tag}/binsider-${version}-x86_64-unknown-linux-musl.tar.gz",
                        aarch64 = "https://github.com/orhun/binsider/releases/download/${tag}/binsider-${version}-aarch64-unknown-linux-musl.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/orhun/binsider/releases/download/${tag}/binsider-${version}-x86_64-apple-darwin.tar.gz",
                        aarch64 = "https://github.com/orhun/binsider/releases/download/${tag}/binsider-${version}-aarch64-apple-darwin.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/orhun/binsider/releases/download/${tag}/binsider--x86_64-pc-windows-msvc.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/orhun/binsider/releases/download/v${version}/binsider-${version}-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "0.3.2" },
            ["0.3.2"] = {
                sha256 = {
                    x86_64 = "fd349c580824f2b52ff7cd6a302aaa774a3fe4beedd9378515bdfecec0d877a3",
                    aarch64 = "a5e745f1e31f1667ec14f6239bac3c31cc5043962624b12dae4182d31b5244e2",
                },
            },
        },
        macosx = {
            source = "https://github.com/orhun/binsider/releases/download/v${version}/binsider-${version}-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "0.3.2" },
            ["0.3.2"] = {
                sha256 = {
                    x86_64 = "1c3cfe24301fdd679ecf165378bb1335bf6401d0077cf3b1bbafe591c846e81a",
                    aarch64 = "08d601a17b6c129bd6cd71aaa76fa5a194fcf21815ccba1c9bfff8b649674fbf",
                },
            },
        },
        windows = {
            deps = { runtime = {"xim:vcruntime"} },
            source = "https://github.com/orhun/binsider/releases/download/v${version}/binsider--x86_64-pc-windows-msvc.zip",
            ["latest"] = { ref = "0.3.2" },
            ["0.3.2"] = {
                sha256 = {
                    x86_64 = "acb806543b1a1c0b09a4da782f6ba8c8042591f694b2124cf602424720c33392",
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
    local files = {"LICENSE-MIT", "LICENSE-APACHE", "README.md"}
    if os.getenv("OS") == "Windows_NT" then
        files[#files + 1] = "binsider.exe"
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                           "binsider: xim:vcruntime payload directory is missing")
        local runtime_files = fs.files(crt .. "/bin")
        assert(#runtime_files > 0, "binsider: xim:vcruntime file inventory is empty")
        for _, src in ipairs(runtime_files) do
            assert(os.isfile(src), "binsider: runtime provider file is missing: " .. src)
            files[#files + 1] = assert(src:gsub("\\", "/"):match("([^/]+)$"))
        end
        return files, runtime_files
    end
    files[#files + 1] = "binsider"
    return files
end

function installed()
    return payload.present(required_files())
end

function install()
    local files, runtime_files = required_files()
    payload.unpack{
        extracted = runtime_files and "binsider-" or ("binsider-" .. pkginfo.version()),
        strip = 1,
    }
    local dir = pkginfo.install_dir()
    if runtime_files then
        -- PE imports VCRUNTIME140.dll: deploy the provider-owned runtime set app-locally.
        for _, src in ipairs(runtime_files) do
            os.cp(src, dir .. "/" .. assert(src:gsub("\\", "/"):match("([^/]+)$")))
        end
    else
        shell.exec({"chmod", "+x", dir .. "/binsider"})
    end
    return payload.require(files)
end

function config()
    xvm.add("binsider", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("binsider")
    return true
end
