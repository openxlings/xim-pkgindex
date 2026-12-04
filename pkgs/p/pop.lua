-- Official archives contain one pop_<version>_<OS>_<arch> directory.
-- Upstream v0.5.0 has no Windows arm64 archive; Linux binaries are static Go ELF.
package = {
    spec = "2",
    name = "pop",
    description = "Send emails from your terminal with a TUI or command-line flags",
    homepage = "https://github.com/charmbracelet/pop",
    repo = "https://github.com/charmbracelet/pop",
    docs = "https://github.com/charmbracelet/pop#readme",
    authors = {"Charmbracelet", "Pop contributors"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools"},
    keywords = {"pop", "email", "smtp", "resend", "tui"},
    programs = {"pop"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/charmbracelet/pop/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/charmbracelet/pop/releases/download/${tag}/pop_${version}_Linux_x86_64.tar.gz",
                        aarch64 = "https://github.com/charmbracelet/pop/releases/download/${tag}/pop_${version}_Linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/charmbracelet/pop/releases/download/${tag}/pop_${version}_Darwin_x86_64.tar.gz",
                        aarch64 = "https://github.com/charmbracelet/pop/releases/download/${tag}/pop_${version}_Darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/charmbracelet/pop/releases/download/${tag}/pop_${version}_Windows_x86_64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/charmbracelet/pop/releases/download/v${version}/pop_${version}_Linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.5.0" },
            ["0.5.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "5017aad5378fede81c5879e4205f869a5a94841df3b65649c0248ab1a6a3d536",
                    aarch64 = "79a4785d48548974a225ad44f160de447e627ba9291e973341c5fcb9fd96e0f5",
                },
            },
        },
        macosx = {
            source = "https://github.com/charmbracelet/pop/releases/download/v${version}/pop_${version}_Darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.5.0" },
            ["0.5.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "108dae3baad6610015ae523d26ab08a27d3d6993de9335549c1c13aabc2ca247",
                    aarch64 = "2a0e8cdc70c51e8e49af54e5e1a366b654376f7f673e2804f1c35ac0b31231ad",
                },
            },
        },
        windows = {
            source = "https://github.com/charmbracelet/pop/releases/download/v${version}/pop_${version}_Windows_${arch_alias}.zip",
            ["latest"] = { ref = "0.5.0" },
            ["0.5.0"] = {
                arch_alias = { x86_64 = "x86_64" },
                sha256 = {
                    x86_64 = "5ef4ac43bb8b0ef256500dbce2d62ed79094742ec1d772a8d1f569c06b2e488e",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    local windows = os.getenv("OS") == "Windows_NT"
        or pkginfo.install_dir():match("^[A-Za-z]:") ~= nil
    return {
        windows and "pop.exe" or "pop", "LICENSE", "README.md",
        "completions/pop.bash", "completions/pop.fish", "completions/pop.zsh",
        "manpages/pop.1.gz",
    }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file() or ""):gsub("\\", "/")
    local extracted = archive:match("([^/]+)%.tar%.gz$") or archive:match("([^/]+)%.zip$")
    if not extracted then error("pop: unsupported archive " .. archive) end
    payload.unpack({ extracted = extracted, strip = 1 })
    return payload.require(required_files())
end

function config()
    xvm.add("pop", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("pop")
    return true
end
