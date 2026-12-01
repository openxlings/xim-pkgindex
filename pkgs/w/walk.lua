-- walk: terminal file manager (antonmedv/walk).
--
-- Upstream v1.14.0 publishes raw executables (not archives). install() moves
-- the downloaded file into this package's directory and marks Unix binaries
-- executable. The upstream terminal UI is interactive; shell setup for its
-- optional `cd` wrapper is intentionally left to the user.
--
-- Official release assets and GitHub release API SHA256 digests were checked
-- against downloaded bytes for every platform/architecture below. Linux
-- binaries are statically linked; Windows assets are PE console executables.

package = {
    spec = "2",
    name = "walk",
    description = "Terminal file manager and directory navigator",
    homepage = "https://github.com/antonmedv/walk",
    repo = "https://github.com/antonmedv/walk",
    docs = "https://github.com/antonmedv/walk#readme",
    maintainers = {"antonmedv"},
    licenses = {"MIT"},
    ci = { mirror = true },

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "tools", "filesystem"},
    keywords = {"walk", "terminal", "file-manager", "navigator", "tui"},
    programs = {"walk"},
    xvm_enable = true,

    -- Only upstream release resources are verified; no CN mirror is declared.
    extensions = {
        autoupdate = {
            source = "https://github.com/antonmedv/walk/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/antonmedv/walk/releases/download/${tag}/walk_linux_amd64",
                            aarch64 = "https://github.com/antonmedv/walk/releases/download/${tag}/walk_linux_arm64",
                        },
                        macosx = {
                            x86_64 = "https://github.com/antonmedv/walk/releases/download/${tag}/walk_darwin_amd64",
                            aarch64 = "https://github.com/antonmedv/walk/releases/download/${tag}/walk_darwin_arm64",
                        },
                        windows = {
                            x86_64 = "https://github.com/antonmedv/walk/releases/download/${tag}/walk_windows_amd64.exe",
                            aarch64 = "https://github.com/antonmedv/walk/releases/download/${tag}/walk_windows_arm64.exe",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/antonmedv/walk/releases/download/v${version}/walk_linux_${arch_alias}",
            ["latest"] = { ref = "1.14.0" },
            ["1.14.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "00d2555d0cc3d5cee71f89724f57150e3ebc4ed1c38fa9da78023e76744dbd3b",
                    aarch64 = "3cb402abb7a281dda2933739afc8d4c7289097f75a162a5f246a61470acb1f0e",
                },
            },
        },
        macosx = {
            source = "https://github.com/antonmedv/walk/releases/download/v${version}/walk_darwin_${arch_alias}",
            ["latest"] = { ref = "1.14.0" },
            ["1.14.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "3e365bfd9da88a577203cfc0c9d665b110a0caaa6e5287c414ac49bb8326b6a3",
                    aarch64 = "92c92679092215b3fdf9254b303145d5fc79050d30bd98212835682c586600c6",
                },
            },
        },
        windows = {
            source = "https://github.com/antonmedv/walk/releases/download/v${version}/walk_windows_${arch_alias}.exe",
            ["latest"] = { ref = "1.14.0" },
            ["1.14.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "f064dc380bbaae9ee0e5785ad5e40754d1679187b4e205dc07e21aa457b469dd",
                    aarch64 = "b6ed78ff461c2e66ca777bdc1ea77af78e27739b0f5224031e0f8c90a878c868",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")

local function _is_windows_payload(file)
    return tostring(file):lower():match("%.exe$") ~= nil
end

function installed()
    local dir = pkginfo.install_dir()
    return os.isfile(dir .. "/walk") or os.isfile(dir .. "/walk.exe")
end

function install()
    local src = pkginfo.install_file()
    local dir = pkginfo.install_dir()
    local is_win = _is_windows_payload(src)
    local target = dir .. (is_win and "/walk.exe" or "/walk")

    os.tryrm(dir)
    os.mkdir(dir)
    os.mv(src, target)
    if not is_win then
        system.exec(string.format([[chmod +x "%s"]], target))
    end
    if not os.isfile(target) then
        error("walk: executable missing after install at " .. target)
    end
    return true
end

function config()
    xvm.add("walk", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("walk")
    return true
end
