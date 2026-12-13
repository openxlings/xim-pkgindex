-- Official v279 archives are flat; the web UI and documentation are embedded.
-- SHA-256 values match the upstream checksums file and GitHub asset digests.
package = {
    spec = "2",
    name = "llama-swap",
    description = "On-demand model switching proxy for OpenAI and Anthropic compatible servers",
    homepage = "https://github.com/mostlygeek/llama-swap",
    repo = "https://github.com/mostlygeek/llama-swap",
    docs = "https://github.com/mostlygeek/llama-swap#readme",
    authors = {"mostlygeek"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"ai", "tools"},
    keywords = {"llama-swap", "llm", "proxy", "openai", "anthropic"},
    programs = {"llama-swap"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/mostlygeek/llama-swap/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/mostlygeek/llama-swap/releases/download/v${version}/llama-swap_${version}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/mostlygeek/llama-swap/releases/download/v${version}/llama-swap_${version}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/mostlygeek/llama-swap/releases/download/v${version}/llama-swap_${version}_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/mostlygeek/llama-swap/releases/download/v${version}/llama-swap_${version}_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/mostlygeek/llama-swap/releases/download/v${version}/llama-swap_${version}_windows_amd64.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/mostlygeek/llama-swap/releases/download/v${version}/llama-swap_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "279" },
            ["279"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "986893f2a3e005a657ceae8a36165dab9352a6dde322af7a2773831fe4062803",
                    aarch64 = "b3f2d7ce81ab82b6804e84f21152daf278f017365e11a17c2f9c1e894b6a024f",
                },
            },
        },
        macosx = {
            source = "https://github.com/mostlygeek/llama-swap/releases/download/v${version}/llama-swap_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "279" },
            ["279"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e326bcbbe5cbb664e5f541701853e9e7524ed65bbaa14eb489c93f5dca602557",
                    aarch64 = "14b8df849e5316af73de34cc7cceb6119d15acfae0c36bd7a342e06b71e3c29d",
                },
            },
        },
        windows = {
            source = "https://github.com/mostlygeek/llama-swap/releases/download/v${version}/llama-swap_${version}_windows_amd64.zip",
            ["latest"] = { ref = "279" },
            ["279"] = {
                sha256 = { x86_64 = "81ce04771af9e79e919a200f6c9a9765293199374286994701e52eab4898a3b6" },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    local exe = pkginfo.platform() == "windows" and "llama-swap.exe" or "llama-swap"
    return { exe, "LICENSE.md", "README.md", "CHANGELOG.md" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local dir = pkginfo.install_dir()
    if pkginfo.platform() == "windows" then
        payload.unpack{}
    else
        -- Extract only this flat archive, not the shared download directory.
        fs.remove(dir)
        fs.mkdir(dir)
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
        system.exec(string.format('chmod +x "%s/llama-swap"', dir))
    end
    payload.require(required_files())
    return true
end

function config()
    xvm.add("llama-swap", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("llama-swap")
    return true
end
