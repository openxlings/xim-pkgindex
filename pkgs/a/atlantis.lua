-- Atlantis is a self-hosted Terraform pull-request automation server. Installing
-- this package only installs the portable CLI; it does not start a server,
-- download Terraform, or change Git/SSH/Terraform configuration. Running Atlantis
-- requires Terraform and configured VCS/webhook credentials outside this package.
package = {
    spec = "2",
    name = "atlantis",
    description = "Self-hosted Terraform pull request automation server",
    homepage = "https://www.runatlantis.io/",
    authors = {"Runatlantis contributors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/runatlantis/atlantis",
    docs = "https://www.runatlantis.io/docs/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"devops", "terraform", "server", "tools"},
    keywords = {"atlantis", "terraform", "pull-request", "automation"},
    programs = {"atlantis"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/runatlantis/atlantis/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/runatlantis/atlantis/releases/download/${tag}/atlantis_linux_amd64.zip",
                        aarch64 = "https://github.com/runatlantis/atlantis/releases/download/${tag}/atlantis_linux_arm64.zip",
                    },
                    macosx = {
                        x86_64 = "https://github.com/runatlantis/atlantis/releases/download/${tag}/atlantis_darwin_amd64.zip",
                        aarch64 = "https://github.com/runatlantis/atlantis/releases/download/${tag}/atlantis_darwin_arm64.zip",
                    },
                    windows = {
                        x86_64 = "https://github.com/runatlantis/atlantis/releases/download/${tag}/atlantis_windows_amd64.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            ["latest"] = { ref = "0.50.0" },
            ["0.50.0"] = {
                x86_64 = { url = "https://github.com/runatlantis/atlantis/releases/download/v0.50.0/atlantis_linux_amd64.zip", sha256 = "f07328d3be2c9704c566a8a02366427b4da3f57e0ef112daebf6829e6b636fe9" },
                aarch64 = { url = "https://github.com/runatlantis/atlantis/releases/download/v0.50.0/atlantis_linux_arm64.zip", sha256 = "457224711d024c4d36a7eb4e705b5be3a0a35b793b812b9bed7be9d67c53356a" },
            },
        },
        macosx = {
            ["latest"] = { ref = "0.50.0" },
            ["0.50.0"] = {
                x86_64 = { url = "https://github.com/runatlantis/atlantis/releases/download/v0.50.0/atlantis_darwin_amd64.zip", sha256 = "9632143d4494afdff7bce8fc5a39a793631f31ac8268480990856b44ba5244ab" },
                aarch64 = { url = "https://github.com/runatlantis/atlantis/releases/download/v0.50.0/atlantis_darwin_arm64.zip", sha256 = "41110c62ef84759dbd3accbc48e50ebf3f879bb7c90999139bc9f063aaa8fb5e" },
            },
        },
        windows = {
            ["latest"] = { ref = "0.50.0" },
            ["0.50.0"] = {
                x86_64 = { url = "https://github.com/runatlantis/atlantis/releases/download/v0.50.0/atlantis_windows_amd64.zip", sha256 = "fa164c4a6c56af37d3d08d6e8454534eeb899342b4f097809b875f1afd53e008" },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.winpath")

local function is_windows()
    return os.getenv("SystemRoot") ~= nil
end

local function executable()
    return is_windows() and "atlantis.exe" or "atlantis"
end

function installed()
    return payload.present({ executable() })
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" or not os.isfile(archive) then
        error("atlantis: release archive is missing: " .. archive)
    end

    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    local normalized = archive:gsub("\\", "/")
    if is_windows() then
        local sysroot = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
        local systar = sysroot .. "\\System32\\tar.exe"
        -- Use Windows' built-in bsdtar explicitly; PATH may select GNU tar.
        system.exec(string.format('%s -xf "%s" -C "%s"', systar, winpath.native(archive), winpath.native(dir)))
    else
        system.exec(string.format('unzip -oq "%s" -d "%s"', normalized, dir))
    end
    return payload.require({ executable() })
end

function config()
    xvm.add("atlantis", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("atlantis")
    return true
end
