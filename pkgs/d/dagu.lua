package = {
    spec = "2",
    name = "dagu",
    description = "A portable, declarative workflow engine and scheduler",
    homepage = "https://github.com/dagucloud/dagu",
    repo = "https://github.com/dagucloud/dagu",
    docs = "https://docs.dagu.cloud",
    licenses = {"GPL-3.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "automation"},
    keywords = {"dagu", "workflow", "scheduler", "dag"},
    programs = {"dagu"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/dagucloud/dagu/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/dagucloud/dagu/releases/download/v${version}/dagu_${version}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/dagucloud/dagu/releases/download/v${version}/dagu_${version}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/dagucloud/dagu/releases/download/v${version}/dagu_${version}_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/dagucloud/dagu/releases/download/v${version}/dagu_${version}_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/dagucloud/dagu/releases/download/v${version}/dagu_${version}_windows_amd64.zip",
                        aarch64 = "https://github.com/dagucloud/dagu/releases/download/v${version}/dagu_${version}_windows_arm64.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/dagucloud/dagu/releases/download/v${version}/dagu_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.28.1" },
            ["2.28.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "f7139a4144a5f5c1691f1490096480fca8abc0cf8b45827ac04ab8935a7365de",
                    aarch64 = "b30a8278d746eebdc897bb8a30e31e0da72ba3e55747d024f3fe40fddaa32167",
                },
            },
        },
        macosx = {
            source = "https://github.com/dagucloud/dagu/releases/download/v${version}/dagu_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.28.1" },
            ["2.28.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "edfa26a91852ee4255a59f90da22de03d47f24f796022185758767cfe60a04df",
                    aarch64 = "25ed2ed4fcb473dad8360d991e0f0c13db1630d7c14c68f205270263034dfc3f",
                },
            },
        },
        windows = {
            source = "https://github.com/dagucloud/dagu/releases/download/v${version}/dagu_${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "2.28.1" },
            ["2.28.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e4ac2444f8c3ef9486d2f2e26fe9e0cf88b20d25ce545180d2a3f98cfe515eb4",
                    aarch64 = "e56ee894d07f1bd20318aeab6b814dd002513ae8abfecae67f0f9af029f3bb44",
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

local function required_files(exe)
    return { exe, "LICENSE", "README.md", "README_SCHEMA.md" }
end

function installed()
    return payload.present(required_files("dagu"))
        or payload.present(required_files("dagu.exe"))
end

function install()
    local archive = pkginfo.install_file()
    local normalized = archive:gsub("\\", "/")
    local dir = pkginfo.install_dir()
    local is_win = normalized:match("%.zip$") ~= nil
    local exe = is_win and "dagu.exe" or "dagu"

    -- Upstream archives are flat. Keep their documentation beside the binary;
    -- never create user workflows/configuration or start any service.
    if is_win then
        payload.unpack{}
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        if os.isfile(archive) then
            shell.exec({ "tar", "-xzf", archive, "-C", dir })
        else
            local parent = normalized:match("^(.*)/[^/]+$") or "."
            for _, rel in ipairs(required_files(exe)) do
                os.mv(parent .. "/" .. rel, dir .. "/" .. rel)
            end
        end
        shell.exec({ "chmod", "+x", dir .. "/" .. exe })
    end
    payload.require(required_files(exe))
    return true
end

function config()
xvm.add("dagu", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("dagu")
    return true
end
