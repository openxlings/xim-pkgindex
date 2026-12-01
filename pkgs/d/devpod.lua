-- DevPod CLI (loft-sh/devpod).
--
-- Distribution is limited to the official standalone CLI assets.  The GUI
-- installers and desktop bundles are intentionally not included.
-- SHA-256 values below were computed from the corresponding v0.6.15 assets
-- downloaded directly from the upstream GitHub release because the release API
-- did not publish asset digests.
--   linux/x86_64  devpod-linux-amd64       cc50bce09229d5a6d448ac1d4494327f4b8f7a20321e5fcee3bfec1aef0d20c5
--   linux/aarch64  devpod-linux-arm64       9226161e0c9f5a45d0f8d1778f940498e787b650f0e0fcf3c29f1f67e7a3f272
--   macosx/x86_64 devpod-darwin-amd64      1205fc8626d9daa011479ded3ce7271359714f0d011acfcf739adf90901a6ee8
--   macosx/aarch64 devpod-darwin-arm64      0c50934f4199732ff37e89708bc5c028ecda75d854a151cb2644e4ba39f4d7f7
--   windows/x86_64 devpod-windows-amd64.exe  1143199442d6340136b0f826e6d371df87dcd9392ea33cb68d4a12e04e1aebcd
package = {
    spec = "2",

    name = "devpod",
    description = "Developer environments CLI; requires a separately configured DevPod provider",
    homepage = "https://devpod.sh/",
    authors = {"Loft Labs"},
    maintainers = {"loft-sh"},
    licenses = {"MPL-2.0"},
    repo = "https://github.com/loft-sh/devpod",
    docs = "https://devpod.sh/docs/getting-started/install",

    ci = { mirror = true },

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"devops", "containers", "cli", "tools"},
    keywords = {"devpod", "devcontainer", "codespaces", "containers", "kubernetes"},

    programs = {"devpod"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/loft-sh/devpod/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/loft-sh/devpod/releases/download/${tag}/devpod-linux-amd64",
                            aarch64 = "https://github.com/loft-sh/devpod/releases/download/${tag}/devpod-linux-arm64",
                        },
                        macosx = {
                            x86_64 = "https://github.com/loft-sh/devpod/releases/download/${tag}/devpod-darwin-amd64",
                            aarch64 = "https://github.com/loft-sh/devpod/releases/download/${tag}/devpod-darwin-arm64",
                        },
                        windows = {
                            x86_64 = "https://github.com/loft-sh/devpod/releases/download/${tag}/devpod-windows-amd64.exe",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/loft-sh/devpod/releases/download/v${version}/devpod-linux-${arch_alias}",
            ["latest"] = { ref = "0.6.15" },
            ["0.6.15"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "cc50bce09229d5a6d448ac1d4494327f4b8f7a20321e5fcee3bfec1aef0d20c5",
                    aarch64 = "9226161e0c9f5a45d0f8d1778f940498e787b650f0e0fcf3c29f1f67e7a3f272",
                },
            },
        },
        macosx = {
            source = "https://github.com/loft-sh/devpod/releases/download/v${version}/devpod-darwin-${arch_alias}",
            ["latest"] = { ref = "0.6.15" },
            ["0.6.15"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "1205fc8626d9daa011479ded3ce7271359714f0d011acfcf739adf90901a6ee8",
                    aarch64 = "0c50934f4199732ff37e89708bc5c028ecda75d854a151cb2644e4ba39f4d7f7",
                },
            },
        },
        windows = {
            -- Upstream publishes a Windows amd64 CLI only; no arm64 CLI asset.
            source = "https://github.com/loft-sh/devpod/releases/download/v${version}/devpod-windows-${arch_alias}.exe",
            ["latest"] = { ref = "0.6.15" },
            ["0.6.15"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "1143199442d6340136b0f826e6d371df87dcd9392ea33cb68d4a12e04e1aebcd",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")

local function is_windows_payload(file, dir)
    local base = (tostring(file or ""):gsub("\\", "/"):match("([^/]+)$") or ""):lower()
    if base:match("%.exe$") or base:match("^devpod%-windows") then
        return true
    end
    if os.getenv("OS") == "Windows_NT" then
        return true
    end
    local d = tostring(dir or "")
    return d:match("^[A-Za-z]:") ~= nil or d:find("\\", 1, true) ~= nil
end

function installed()
    local dir = pkginfo.install_dir()
    return os.isfile(dir .. "/devpod") or os.isfile(dir .. "/devpod.exe")
end

function install()
    local src = pkginfo.install_file()
    local dir = pkginfo.install_dir()
    local is_windows = is_windows_payload(src, dir)
    local target = dir .. (is_windows and "/devpod.exe" or "/devpod")

    if not os.isfile(src) then
        error("devpod: downloaded CLI not found at " .. tostring(src))
    end

    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(src, target)
    if not is_windows then
        system.exec(string.format([[chmod +x "%s"]], target))
    end
    if not os.isfile(target) then
        error("devpod: executable missing after install at " .. target)
    end
    return true
end

function config()
    xvm.add("devpod", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("devpod")
    return true
end
