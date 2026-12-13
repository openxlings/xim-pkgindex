-- Upstream zip files contain one bob-<platform>-<arch>/ directory. Unix
-- executables are stored as 0644. Replace the bundled Windows runtime with
-- app-local DLLs from the index's maintained xim:vcruntime provider.
package = {
    spec = "2",
    name = "bob",
    description = "A cross-platform Neovim version manager",
    homepage = "https://github.com/MordechaiHadad/bob",
    repo = "https://github.com/MordechaiHadad/bob",
    docs = "https://github.com/MordechaiHadad/bob#usage",
    licenses = { "MIT" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools" },
    keywords = { "neovim", "version-manager" },
    programs = { "bob" },
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/MordechaiHadad/bob/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/MordechaiHadad/bob/releases/download/${tag}/bob-linux-x86_64.zip",
                        aarch64 = "https://github.com/MordechaiHadad/bob/releases/download/${tag}/bob-linux-arm.zip",
                    },
                    macosx = {
                        x86_64 = "https://github.com/MordechaiHadad/bob/releases/download/${tag}/bob-macos-x86_64.zip",
                        aarch64 = "https://github.com/MordechaiHadad/bob/releases/download/${tag}/bob-macos-arm.zip",
                    },
                    windows = {
                        x86_64 = "https://github.com/MordechaiHadad/bob/releases/download/${tag}/bob-windows-x86_64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/MordechaiHadad/bob/releases/download/v${version}/bob-linux-${arch_alias}.zip",
            ["latest"] = { ref = "4.3.0" },
            ["4.3.0"] = {
                arch_alias = { aarch64 = "arm" },
                sha256 = {
                    x86_64 = "5c8fa75c47d53062d121284be6fe0c6ede37ad722722170411b0056b991b62e0",
                    aarch64 = "63d541d4f2d68d6e68e9ff61e5c995c699fe9392ac6105efdb9a41a87e421c2d",
                },
            },
        },
        macosx = {
            source = "https://github.com/MordechaiHadad/bob/releases/download/v${version}/bob-macos-${arch_alias}.zip",
            ["latest"] = { ref = "4.3.0" },
            ["4.3.0"] = {
                arch_alias = { aarch64 = "arm" },
                sha256 = {
                    x86_64 = "eef28814c99a5a7b20af1fe4ec2acd4413e89076531f499657f9dbc079f7b3c4",
                    aarch64 = "7aa4e005d0dfabb18d6b186dfc163d92adb8803a8499b40880717ee0ef8ee167",
                },
            },
        },
        windows = {
            deps = { runtime = { "xim:vcruntime" } },
            source = "https://github.com/MordechaiHadad/bob/releases/download/v${version}/bob-windows-${arch}.zip",
            ["latest"] = { ref = "4.3.0" },
            ["4.3.0"] = {
                sha256 = {
                    x86_64 = "d029679c0df0a175192a7b79e6a28169515880c44674b1aa174339e5ce01e772",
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
    if tostring(pkginfo.install_file()):match("bob%-windows%-") then
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                           "bob: xim:vcruntime payload directory is missing")
        local files = { "bob.exe" }
        local runtime_files = fs.files(crt .. "/bin")
        assert(#runtime_files > 0, "bob: xim:vcruntime file inventory is empty")
        for _, src in ipairs(runtime_files) do
            assert(os.isfile(src), "bob: runtime provider file is missing: " .. src)
            files[#files + 1] = assert(src:gsub("\\", "/"):match("([^/]+)$"))
        end
        return files, runtime_files
    end
    return { "bob" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local extracted = archive:match("([^/]+)%.zip$")
    payload.unpack { extracted = extracted, strip = 1 }
    local files, runtime_files = required_files()
    if runtime_files then
        for i, src in ipairs(runtime_files) do
            os.cp(src, pkginfo.install_dir() .. "/" .. files[i + 1])
        end
    else
        shell.exec { "chmod", "+x", pkginfo.install_dir() .. "/bob" }
    end
    return payload.require(files)
end

function config()
    xvm.add("bob", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("bob")
    return true
end
