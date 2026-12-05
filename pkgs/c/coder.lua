-- Coder CLI, using the unmodified official release archives and checksums.
-- Only the CLI shim is registered: no server, login, service, or user config.
-- Preserve both licenses: upstream bundles AGPL code and enterprise features.
package = {
    spec = "2",
    name = "coder",
    description = "CLI for Coder self-hosted cloud development environments",
    homepage = "https://coder.com",
    authors = {"Coder Technologies Inc."},
    maintainers = {"https://github.com/coder/coder/graphs/contributors"},
    licenses = {"AGPL-3.0-only", "LicenseRef-Coder-Enterprise"},
    repo = "https://github.com/coder/coder",
    docs = "https://coder.com/docs",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"development", "cloud", "cli"},
    keywords = {"coder", "workspaces", "remote-development"},
    programs = {"coder"},
    xvm_enable = true,
    xpm = {
        linux = {
            source = "https://github.com/coder/coder/releases/download/v${version}/coder_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.38.11" },
            ["2.38.11"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "64b70b4fd1a726ac77b2abb1713951af1a42d0b3538a619993e66edb7eb3c52c",
                    aarch64 = "c3243d3613270e0df7d7ff05686f00496aafd8de9346ea1453d1849af9981d06",
                },
            },
        },
        macosx = {
            source = "https://github.com/coder/coder/releases/download/v${version}/coder_${version}_darwin_${arch_alias}.zip",
            ["latest"] = { ref = "2.38.11" },
            ["2.38.11"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "5b75794bcc0ef0a2439e55b355057fcf37134d56b9c29c08d83ac0e5ef6f9e64",
                    aarch64 = "3de6b23b77e0343361d05bff9a2a85c316ed59a5d1576f988ecaff1a24cbee50",
                },
            },
        },
        windows = {
            source = "https://github.com/coder/coder/releases/download/v${version}/coder_${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "2.38.11" },
            ["2.38.11"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "1508e7c0c963232e1f3199cc48f033e58050d787d02dbb236794082373a66b8b",
                    aarch64 = "ccf413757b805068e84d64f146637adde77d242b8ace5b091227b843179e494e",
                },
            },
        },
    },
    extensions = {
        autoupdate = {
            source = "https://github.com/coder/coder/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/coder/coder/releases/download/${tag}/coder_${version}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/coder/coder/releases/download/${tag}/coder_${version}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/coder/coder/releases/download/${tag}/coder_${version}_darwin_amd64.zip",
                        aarch64 = "https://github.com/coder/coder/releases/download/${tag}/coder_${version}_darwin_arm64.zip",
                    },
                    windows = {
                        x86_64 = "https://github.com/coder/coder/releases/download/${tag}/coder_${version}_windows_amd64.zip",
                        aarch64 = "https://github.com/coder/coder/releases/download/${tag}/coder_${version}_windows_arm64.zip",
                    },
                } },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files(windows)
    return { windows and "coder.exe" or "coder", "LICENSE", "LICENSE.enterprise", "README.md" }
end

function installed()
    return payload.present(required_files(false)) or payload.present(required_files(true))
end

function install()
    local archive = tostring(pkginfo.install_file())
    local normalized = archive:gsub("\\", "/")
    local parent = normalized:match("^(.*)/[^/]+$") or "."
    local windows = normalized:find("_windows_", 1, true) ~= nil
    local files = required_files(windows)
    local dir = pkginfo.install_dir()

    if windows then
        payload.unpack{}
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        if os.isfile(archive) then
            if normalized:match("%.zip$") then
                system.exec(string.format('unzip -q -o "%s" -d "%s"', archive, dir))
            else
                system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
            end
        else
            for _, file in ipairs(files) do
                local source = parent .. "/" .. file
                if os.isfile(source) then os.mv(source, dir .. "/" .. file) end
            end
        end
        system.exec(string.format('chmod +x "%s/coder"', dir))
    end
    payload.require(files)
    return true
end

function config()
    xvm.add("coder", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("coder")
    return true
end
