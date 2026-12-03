-- Official flat tarballs contain openfga (openfga.exe on Windows) and assets/.
-- Only the CLI is registered; database setup and server startup are user actions.
package = {
    spec = "2",
    name = "openfga",
    description = "High-performance fine-grained authorization engine inspired by Google Zanzibar",
    homepage = "https://openfga.dev",
    authors = {"OpenFGA Authors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/openfga/openfga",
    docs = "https://openfga.dev/docs",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"security", "devops", "tools"},
    keywords = {"openfga", "authorization", "permissions", "zanzibar"},
    programs = {"openfga"},
    xvm_enable = true,

    -- Only verified upstream assets are declared; no CN mirror is assumed.
    extensions = {
        autoupdate = {
            source = "https://github.com/openfga/openfga/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/openfga/openfga/releases/download/${tag}/openfga_${version}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/openfga/openfga/releases/download/${tag}/openfga_${version}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/openfga/openfga/releases/download/${tag}/openfga_${version}_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/openfga/openfga/releases/download/${tag}/openfga_${version}_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/openfga/openfga/releases/download/${tag}/openfga_${version}_windows_amd64.tar.gz",
                        aarch64 = "https://github.com/openfga/openfga/releases/download/${tag}/openfga_${version}_windows_arm64.tar.gz",
                    },
                } },
            },
        },
    },

    -- SHA256 values from the official v1.23.0 checksums.txt.
    xpm = {
        source = "https://github.com/openfga/openfga/releases/download/v${version}/openfga_${version}_${os}_${arch_alias}.tar.gz",
        linux = {
            ["latest"] = { ref = "1.23.0" },
            ["1.23.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "06a02dc0034188eb35004aed0a010f41d332e31a6b4db4c75e1d89de05fc1441",
                    aarch64 = "313187ab37b3d816ee64d564ea77846ba4040bfba551abb0cee1c8a1ba5851c5",
                },
            },
        },
        macosx = {
            source = "https://github.com/openfga/openfga/releases/download/v${version}/openfga_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.23.0" },
            ["1.23.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "bae2f937c1ff588eccc7c0d5c03fadc5c11ee9391d47a1026ae259aafb334f57",
                    aarch64 = "2d3ee4a739bcf0f48cea2d575a311ac82bd762836fc4681987f1eeb792d403d7",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "1.23.0" },
            ["1.23.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "12722388d88e5f8494423b60823103fd6aa58ceda56e499d2ec2cc676a6ae4cb",
                    aarch64 = "5baebdda9700c4cb0e30e1f91100510f540f4bd3271b3aa5339f12557e9bbe18",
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

function installed()
    return payload.present({ "openfga" }) or payload.present({ "openfga.exe" })
end

function install()
    local archive = pkginfo.install_file()
    local dir = pkginfo.install_dir()
    local is_windows = archive:match("_windows_") ~= nil
    local exe = is_windows and "openfga.exe" or "openfga"

    -- Do not move the shared extraction directory of these flat archives.
    os.tryrm(dir)
    fs.mkdir_p(dir)
    if is_windows then
        local root = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
        local tar = root .. "\\System32\\tar.exe"
        -- exec-quoting-ok: cmd.exe needs the first system-tar token unquoted.
        system.exec(tar .. " -xzf " .. shell.quote(winpath.native(archive))
            .. " -C " .. shell.quote(winpath.native(dir)))
    else
        shell.exec({ "tar", "-xzf", archive, "-C", dir })
        shell.exec({ "chmod", "+x", dir .. "/" .. exe })
    end
    return payload.require({ exe })
end

function config()
    xvm.add("openfga", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("openfga")
    return true
end
