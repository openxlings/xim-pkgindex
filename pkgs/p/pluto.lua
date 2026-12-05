-- Official flat tar.gz archives, including Windows, contain LICENSE, README.md,
-- and pluto/pluto.exe. Linux binaries are static; macOS uses system libraries;
-- Windows imports only kernel32.dll. No Kubernetes cluster is needed for files.
package = {
    spec = "2",
    name = "pluto",
    description = "Detect deprecated and removed Kubernetes API versions in manifests and Helm releases",
    homepage = "https://pluto.docs.fairwinds.com",
    repo = "https://github.com/FairwindsOps/pluto",
    docs = "https://pluto.docs.fairwinds.com",
    maintainers = {"FairwindsOps"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "tools", "kubernetes"},
    keywords = {"pluto", "kubernetes", "deprecated", "api", "helm"},
    programs = {"pluto"},
    xvm_enable = true,

    -- Only official upstream assets; no CN mirror has been verified.
    extensions = {
        autoupdate = {
            source = "https://github.com/FairwindsOps/pluto/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/FairwindsOps/pluto/releases/download/${tag}/pluto_${version}_linux_amd64.tar.gz",
                            aarch64 = "https://github.com/FairwindsOps/pluto/releases/download/${tag}/pluto_${version}_linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/FairwindsOps/pluto/releases/download/${tag}/pluto_${version}_darwin_amd64.tar.gz",
                            aarch64 = "https://github.com/FairwindsOps/pluto/releases/download/${tag}/pluto_${version}_darwin_arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/FairwindsOps/pluto/releases/download/${tag}/pluto_${version}_windows_amd64.tar.gz",
                            aarch64 = "https://github.com/FairwindsOps/pluto/releases/download/${tag}/pluto_${version}_windows_arm64.tar.gz",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/FairwindsOps/pluto/releases/download/v${version}/pluto_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "5.24.6" },
            ["5.24.6"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e0c9517bb6fd3c7d5062432e538593195c7f73a477736a5f48760f171cc4b78e",
                    aarch64 = "6e6bc150cf89ca4b10003c24fe01bb3f3dcc9babe9fe370da14003444c194898",
                },
            },
        },
        macosx = {
            source = "https://github.com/FairwindsOps/pluto/releases/download/v${version}/pluto_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "5.24.6" },
            ["5.24.6"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "a0009fb43d27351eebc37f521189cee87d6a0e1069b4b5e89e91138c5c5ccdb4",
                    aarch64 = "457c732f17d95ce000e64c63fb3e604db1af1574b7570546145253e15e670f5c",
                },
            },
        },
        windows = {
            source = "https://github.com/FairwindsOps/pluto/releases/download/v${version}/pluto_${version}_windows_${arch_alias}.tar.gz",
            ["latest"] = { ref = "5.24.6" },
            ["5.24.6"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "31198fd4873be04ec44d55e0973455a57c47126df84869c66bbc3484a7562df2",
                    aarch64 = "0d5eb1465083f073f10a52aa9a6fb727f85f3f788070596069d2141034e0a7f0",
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
        or pkginfo.install_dir():match("^[A-Za-z]:") ~= nil
end

local function required_files()
    return {is_windows() and "pluto.exe" or "pluto", "LICENSE", "README.md"}
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then error("pluto: install_file is empty") end
    local dir = pkginfo.install_dir()
    local files = required_files()
    os.tryrm(dir)
    fs.mkdir_p(dir)

    -- Extract only this archive, never the shared flat-archive cache directory.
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
                error("pluto: missing extracted file " .. parent .. "/" .. file)
            end
            os.mv(parent .. "/" .. file, dir .. "/" .. file)
        end
    end
    if not is_windows() then shell.exec({"chmod", "+x", dir .. "/pluto"}) end
    payload.require(files)
    return true
end

function config()
    xvm.add("pluto", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("pluto")
    return true
end
