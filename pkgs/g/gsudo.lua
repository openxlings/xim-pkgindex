package = {
    spec = "2",
    name = "gsudo",
    description = "A sudo-like command elevation tool for Windows (portable, no system configuration)",
    homepage = "https://gerardog.github.io/gsudo/",
    repo = "https://github.com/gerardog/gsudo",
    docs = "https://gerardog.github.io/gsudo/docs/intro",
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "cli"},
    keywords = {"sudo", "windows", "elevation", "uac", "portable"},
    programs = {"gsudo"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/gerardog/gsudo/releases",
            resources = {
                GLOBAL = { url = {
                    windows = {
                        x86_64 = "https://github.com/gerardog/gsudo/releases/download/${tag}/gsudo.portable.zip",
                        aarch64 = "https://github.com/gerardog/gsudo/releases/download/${tag}/gsudo.portable.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        source = "https://github.com/gerardog/gsudo/releases/download/v${version}/gsudo.portable.zip",
        windows = {
            ["latest"] = { ref = "2.6.1" },
            ["2.6.1"] = {
                -- One upstream ZIP contains both native AOT executables.
                sha256 = {
                    x86_64 = "21130bf178d7b9891207f00bff56f05b6b363ce9cec7b2d084e45fb12ee51f44",
                    aarch64 = "21130bf178d7b9891207f00bff56f05b6b363ce9cec7b2d084e45fb12ee51f44",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    local files = {}
    for _, arch in ipairs({"x64", "arm64"}) do
        for _, name in ipairs({"gsudo.exe", "gsudo", "gsudoModule.psd1", "gsudoModule.psm1",
                               "Invoke-gsudo.ps1", "Invoke-ElevatedCommand.ps1"}) do
            files[#files + 1] = arch .. "/" .. name
        end
    end
    return files
end

-- The universal archive cannot identify the host through its filename.
-- Windows supplies the native architecture even to a WOW64 process through
-- PROCESSOR_ARCHITEW6432; os.arch() is unavailable in older hook runtimes.
local function native_bindir()
    local arch = (os.getenv("PROCESSOR_ARCHITEW6432") or os.getenv("PROCESSOR_ARCHITECTURE") or ""):lower()
    local dirs = { amd64 = "x64", arm64 = "arm64" }
    local dir = dirs[arch]
    if not dir then error("gsudo: unsupported Windows processor architecture: " .. arch) end
    return pkginfo.install_dir() .. "/" .. dir
end

function installed()
    return payload.present(required_files())
end

function install()
    payload.unpack()
    return payload.require(required_files())
end

function config()
    -- Portable only: do not invoke the MSI, config, cache, or elevation verbs.
    -- The bundled PowerShell module stays available for explicit Import-Module;
    -- no PowerShell profile, module path, registry, service, or sudo alias is changed.
    xvm.add("gsudo", { bindir = native_bindir() })
    return true
end

function uninstall()
    xvm.remove("gsudo")
    return true
end
