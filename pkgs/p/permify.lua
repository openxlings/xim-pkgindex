-- Official flat archives contain the CLI, LICENSE and README.md only.
-- darwin_all is a Mach-O universal binary with x86_64 and arm64 slices.
-- LICENSE in v1.7.6 is AGPL-3.0, despite stale Apache-2.0 packaging metadata.
-- No database, daemon, service, or user configuration is installed or started.
package = {
    spec = "2",
    name = "permify",
    description = "Fine-grained authorization service and policy engine based on Google Zanzibar",
    homepage = "https://permify.co",
    authors = {"Permify Authors"},
    licenses = {"AGPL-3.0"},
    repo = "https://github.com/Permify/permify",
    docs = "https://docs.permify.co",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"security", "tools"},
    keywords = {"permify", "authorization", "policy", "zanzibar"},
    programs = {"permify"},
    xvm_enable = true,

    -- Only official upstream assets: no unverified regional mirror.
    extensions = {
        autoupdate = {
            source = "https://github.com/Permify/permify/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/Permify/permify/releases/download/${tag}/permify_${version}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/Permify/permify/releases/download/${tag}/permify_${version}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/Permify/permify/releases/download/${tag}/permify_${version}_darwin_all.tar.gz",
                        aarch64 = "https://github.com/Permify/permify/releases/download/${tag}/permify_${version}_darwin_all.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/Permify/permify/releases/download/${tag}/permify_${version}_windows_amd64.tar.gz",
                        aarch64 = "https://github.com/Permify/permify/releases/download/${tag}/permify_${version}_windows_arm64.tar.gz",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/Permify/permify/releases/download/v${version}/permify_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.7.6" },
            ["1.7.6"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "112b9d669e7cd47e52c1384cbfbdefbe29f3872a3d41756f5ba9a26f800bf199",
                    aarch64 = "b3cf84646fc9f97814cb38a7542fccbc6db232f41615c800db710a93c2e9640b",
                },
            },
        },
        macosx = {
            source = "https://github.com/Permify/permify/releases/download/v${version}/permify_${version}_darwin_all.tar.gz",
            ["latest"] = { ref = "1.7.6" },
            ["1.7.6"] = {
                sha256 = {
                    x86_64 = "f02176736e1c6f9a2fede69e430b925e8ec8b8cf91e65317ea85be3542bc4e3c",
                    aarch64 = "f02176736e1c6f9a2fede69e430b925e8ec8b8cf91e65317ea85be3542bc4e3c",
                },
            },
        },
        windows = {
            source = "https://github.com/Permify/permify/releases/download/v${version}/permify_${version}_windows_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.7.6" },
            ["1.7.6"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "0a03e6205155391c777805e5d60f16ac166d76342d3e327a3f7e135b42545cd7",
                    aarch64 = "f06d2ea1538e14d10a1f3b9f8228c3a38c1c646711aead5a4cf22cd50ba5937d",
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
import("xim.pkgindex.winpath")

local function is_windows()
    return os.getenv("OS") == "Windows_NT"
end

local function required_files()
    return {is_windows() and "permify.exe" or "permify", "LICENSE", "README.md"}
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = pkginfo.install_file()
    local dir = pkginfo.install_dir()
    local files = required_files()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    -- Flat archives must not move the shared extraction/cache directory.
    if os.isfile(archive) then
        if is_windows() then
            local root = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
            shell.exec({root .. "\\System32\\tar.exe", "-xzf", winpath.native(archive), "-C", winpath.native(dir)})
        else
            shell.exec({"tar", "-xzf", archive, "-C", dir})
        end
    else
        -- Older clients can remove the archive after pre-extracting it.
        local parent = archive:gsub("\\", "/"):match("^(.*)/[^/]+$") or "."
        for _, file in ipairs(files) do
            if not os.isfile(parent .. "/" .. file) then
                error("permify: missing extracted file " .. parent .. "/" .. file)
            end
            os.mv(parent .. "/" .. file, dir .. "/" .. file)
        end
    end
    if not is_windows() then shell.exec({"chmod", "+x", dir .. "/permify"}) end
    payload.require(files)
    return true
end

function config()
    xvm.add("permify", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("permify")
    return true
end
