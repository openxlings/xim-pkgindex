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
            ["latest"] = { ref = "2.40.0" },
            ["2.38.11"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "64b70b4fd1a726ac77b2abb1713951af1a42d0b3538a619993e66edb7eb3c52c",
                    aarch64 = "c3243d3613270e0df7d7ff05686f00496aafd8de9346ea1453d1849af9981d06",
                },
            },
            ["2.40.0"] = {
                arch_alias = {
                    x86_64 = "amd64",
                    aarch64 = "arm64",
                },
                sha256 = {
                    x86_64 = "9c06db4a22260ecb3cea6aace490ec1bfb1a924d73c2a0bbe8eb085d697af30a",
                    aarch64 = "c40afa483f2853cdafcf73a5a1d1d40f0ca4343a5ffdf23dd145aed0a5f55cea",
                },
            },
        },
        macosx = {
            source = "https://github.com/coder/coder/releases/download/v${version}/coder_${version}_darwin_${arch_alias}.zip",
            ["latest"] = { ref = "2.40.0" },
            ["2.38.11"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "5b75794bcc0ef0a2439e55b355057fcf37134d56b9c29c08d83ac0e5ef6f9e64",
                    aarch64 = "3de6b23b77e0343361d05bff9a2a85c316ed59a5d1576f988ecaff1a24cbee50",
                },
            },
            ["2.40.0"] = {
                arch_alias = {
                    x86_64 = "amd64",
                    aarch64 = "arm64",
                },
                sha256 = {
                    x86_64 = "9a0278b39f020819e6799e3f771e567234496bea0376b5fa282a735b1c0c365c",
                    aarch64 = "7a150695e8c9b89efa48dbe9f4830760b9047e5d7e36b600a304274d2f32b90b",
                },
            },
        },
        windows = {
            source = "https://github.com/coder/coder/releases/download/v${version}/coder_${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "2.40.0" },
            ["2.38.11"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "1508e7c0c963232e1f3199cc48f033e58050d787d02dbb236794082373a66b8b",
                    aarch64 = "ccf413757b805068e84d64f146637adde77d242b8ace5b091227b843179e494e",
                },
            },
            ["2.40.0"] = {
                arch_alias = {
                    x86_64 = "amd64",
                    aarch64 = "arm64",
                },
                sha256 = {
                    x86_64 = "84f21500e7a8b11b03cf77d1849e6cee413af2e2a18500493c5f9d47d7515a4a",
                    aarch64 = "6c4654a9bc345b55583337e7f64feac2482222da4cb379b288a43c5176cbbde2",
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
