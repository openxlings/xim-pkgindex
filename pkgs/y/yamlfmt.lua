-- Upstream archives are flat tar.gz files on every platform, including Windows.
package = {
    spec = "2",
    name = "yamlfmt",
    description = "An extensible command-line formatter and linter for YAML files",
    homepage = "https://github.com/google/yamlfmt",
    repo = "https://github.com/google/yamlfmt",
    docs = "https://github.com/google/yamlfmt#readme",
    authors = {"Google", "yamlfmt contributors"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "formatter"},
    keywords = {"yaml", "formatter", "lint"},
    programs = {"yamlfmt"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/google/yamlfmt/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/google/yamlfmt/releases/download/${tag}/yamlfmt_${version}_Linux_x86_64.tar.gz",
                        aarch64 = "https://github.com/google/yamlfmt/releases/download/${tag}/yamlfmt_${version}_Linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/google/yamlfmt/releases/download/${tag}/yamlfmt_${version}_Darwin_x86_64.tar.gz",
                        aarch64 = "https://github.com/google/yamlfmt/releases/download/${tag}/yamlfmt_${version}_Darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/google/yamlfmt/releases/download/${tag}/yamlfmt_${version}_Windows_x86_64.tar.gz",
                        aarch64 = "https://github.com/google/yamlfmt/releases/download/${tag}/yamlfmt_${version}_Windows_arm64.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/google/yamlfmt/releases/download/v${version}/yamlfmt_${version}_Linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.21.0" },
            ["0.21.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "1f300d9257b232bb3b541d7fb1b0e6b3c121bcbab381c86cd38cb8722be8a566",
                    aarch64 = "5b2689c963b177271330c5ce8ca7396751107e5a826be46f03d2cb9b6f0c7784",
                },
            },
        },
        macosx = {
            source = "https://github.com/google/yamlfmt/releases/download/v${version}/yamlfmt_${version}_Darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.21.0" },
            ["0.21.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "060e943bcb8583c456810eb1ff4721b4f46c4a0c1a4432449d5dc3bbfe29a22b",
                    aarch64 = "4b417ecb94339d57e4c122ecc948c1a00fe328b5853266de9806e652a92858fa",
                },
            },
        },
        windows = {
            source = "https://github.com/google/yamlfmt/releases/download/v${version}/yamlfmt_${version}_Windows_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.21.0" },
            ["0.21.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "07f80ce5d741eb4b0a9380ac78a19c7cb5bd44e2a9a47a5a04839e3ba54dd463",
                    aarch64 = "c1e64d1c72ca8986bc5b8c8edd4ec89f0627804e7e08f8de9f4b484cb5cad897",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")
import("xim.pkgindex.winpath")

local function required_files()
    return { pkginfo.platform() == "windows" and "yamlfmt.exe" or "yamlfmt", "LICENSE", "README.md" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = pkginfo.install_file()
    local dir = pkginfo.install_dir()
    local files = required_files()
    fs.remove(dir)
    fs.mkdir_p(dir)
    if os.isfile(archive) then
        if pkginfo.platform() == "windows" then
            local root = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
            -- exec-quoting-ok: cmd.exe must see the system tar executable as the first unquoted token.
            system.exec(root .. "\\System32\\tar.exe -xzf " .. shell.quote(winpath.native(archive))
                .. " -C " .. shell.quote(winpath.native(dir)))
        else
            shell.exec({"tar", "-xzf", archive, "-C", dir})
        end
    else
        -- Older clients leave a flat archive's extracted files beside the download.
        local parent = archive:gsub("\\", "/"):match("^(.*)/[^/]+$") or "."
        for _, file in ipairs(files) do
            local src = parent .. "/" .. file
            if not os.isfile(src) then error("yamlfmt: missing extracted file " .. src) end
            fs.move(src, dir .. "/" .. file)
        end
    end
    if pkginfo.platform() ~= "windows" then
        shell.exec({"chmod", "+x", dir .. "/yamlfmt"})
    end
    return payload.require(files)
end

function config()
    xvm.add("yamlfmt", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("yamlfmt")
    return true
end
