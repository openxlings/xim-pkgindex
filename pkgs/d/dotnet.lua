-- https://learn.microsoft.com/en-gb/dotnet/core/install/linux-scripted-manual
-- https://learn.microsoft.com/en-gb/dotnet/core/tools/dotnet-install-script
-- https://learn.microsoft.com/en-us/dotnet/core/install/remove-runtime-sdk-versions?pivots=os-linux#scripted-or-manual

local linux_install_script = "https://dot.net/v1/dotnet-install.sh"
local windows_install_script = "https://dot.net/v1/dotnet-install.ps1"

package = {
    spec = "1",

    name = "dotnet",
    description = ".NET is the free, open-source, cross-platform framework",
    homepage = "https://dotnet.microsoft.com/",
    maintainers = {"Microsoft"},
    licenses = {"MIT"},
    repo = "https://github.com/dotnet/sdk",
    docs = "https://learn.microsoft.com/dotnet",

    -- xim pkg info
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable", -- dev, stable, deprecated
    categories = {"dotnet"},
    keywords = {"cross-platform", ".net", "dotnet"},

    xpm = {
        windows = {
            ["latest"] = { ref = "11.0" },
            ["11.0"] = { url = windows_install_script, sha256 = nil },
            ["10.0"] = { url = windows_install_script, sha256 = nil },
            ["9.0"] = { url = windows_install_script, sha256 = nil },
            ["8.0"] = { url = windows_install_script, sha256 = nil },
        },
        linux = {
            ["latest"] = { ref = "11.0" },
            ["11.0"] = { url = linux_install_script, sha256 = { x86_64 = "082f7685e156738a1b2e2ed8381a621870d4ce8e8c59278034556f05c186eb2e", aarch64 = "082f7685e156738a1b2e2ed8381a621870d4ce8e8c59278034556f05c186eb2e" } },
            ["10.0"] = { url = linux_install_script, sha256 = { x86_64 = "082f7685e156738a1b2e2ed8381a621870d4ce8e8c59278034556f05c186eb2e", aarch64 = "082f7685e156738a1b2e2ed8381a621870d4ce8e8c59278034556f05c186eb2e" } },
            ["9.0"] = { url = linux_install_script, sha256 = { x86_64 = "082f7685e156738a1b2e2ed8381a621870d4ce8e8c59278034556f05c186eb2e", aarch64 = "082f7685e156738a1b2e2ed8381a621870d4ce8e8c59278034556f05c186eb2e" } },
            ["8.0"] = { url = linux_install_script, sha256 = { x86_64 = "082f7685e156738a1b2e2ed8381a621870d4ce8e8c59278034556f05c186eb2e", aarch64 = "082f7685e156738a1b2e2ed8381a621870d4ce8e8c59278034556f05c186eb2e" } },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.log")
import("xim.libxpkg.fs")
import("xim.pkgindex.payload")

function install()
    local install_cmd = ""
    if os.host() == "windows" then
        install_cmd = [[powershell -ExecutionPolicy Bypass -File ]] .. pkginfo.install_file() ..
            " -Channel " .. pkginfo.version() ..
            " -InstallDir " .. pkginfo.install_dir()
    else
        install_cmd = payload.place("dotnet-install.sh") ..
            " --channel " .. pkginfo.version() ..
            " --install-dir " .. pkginfo.install_dir()
    end
    log.debug("exec: " .. install_cmd)
    os.exec(install_cmd)
    if os.host() ~= "windows" then fs.remove(path.join(pkginfo.install_dir(), "dotnet-install.sh")) end
    return true
end

function config()
    xvm.add("dotnet", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("dotnet")
    return true
end