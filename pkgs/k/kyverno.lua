-- Kyverno's standalone Kubernetes policy CLI (not the controllers, CRDs, or Helm charts).
--
-- Verified against upstream v1.20.0 checksums.txt and the downloaded native
-- Linux x86_64 archive. Each platform archive is flat and contains kyverno
-- (or kyverno.exe on Windows) plus LICENSE.
package = {
    spec = "2",

    name = "kyverno",
    description = "Standalone Kyverno CLI for Kubernetes-native policy management",
    homepage = "https://kyverno.io/",
    authors = {"Kyverno Authors"},
    maintainers = {"https://github.com/kyverno/kyverno/graphs/contributors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/kyverno/kyverno",
    docs = "https://kyverno.io/docs/kyverno-cli/",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"kubernetes", "devops", "policy", "cli", "tools"},
    keywords = {"kyverno", "kubernetes", "policy", "cli"},

    programs = {"kyverno"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/kyverno/kyverno/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/kyverno/kyverno/releases/download/${tag}/kyverno-cli_${tag}_linux_x86_64.tar.gz",
                            aarch64 = "https://github.com/kyverno/kyverno/releases/download/${tag}/kyverno-cli_${tag}_linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/kyverno/kyverno/releases/download/${tag}/kyverno-cli_${tag}_darwin_x86_64.tar.gz",
                            aarch64 = "https://github.com/kyverno/kyverno/releases/download/${tag}/kyverno-cli_${tag}_darwin_arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/kyverno/kyverno/releases/download/${tag}/kyverno-cli_${tag}_windows_x86_64.zip",
                            aarch64 = "https://github.com/kyverno/kyverno/releases/download/${tag}/kyverno-cli_${tag}_windows_arm64.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            ["latest"] = { ref = "1.20.0" },
            ["1.20.0"] = {
                x86_64 = {
                    url = "https://github.com/kyverno/kyverno/releases/download/v1.20.0/kyverno-cli_v1.20.0_linux_x86_64.tar.gz",
                    sha256 = "06b8f3ca7b5626473be8fb4d343ad54ab84e317142766f72420e7d44b80942e2",
                },
                aarch64 = {
                    url = "https://github.com/kyverno/kyverno/releases/download/v1.20.0/kyverno-cli_v1.20.0_linux_arm64.tar.gz",
                    sha256 = "7d002205369f8ebb8a5570efb6a1bfc4fa02e67ca74d6d8cf2f27783e0e54759",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "1.20.0" },
            ["1.20.0"] = {
                x86_64 = {
                    url = "https://github.com/kyverno/kyverno/releases/download/v1.20.0/kyverno-cli_v1.20.0_darwin_x86_64.tar.gz",
                    sha256 = "2e31ed3df7fda3252a74c897eb6b7b581e634e0759796b43ce0d2472d7376275",
                },
                aarch64 = {
                    url = "https://github.com/kyverno/kyverno/releases/download/v1.20.0/kyverno-cli_v1.20.0_darwin_arm64.tar.gz",
                    sha256 = "9f7e537bdf39ff4f1819d978aec791a4dafa1cfd382f75f53baf422702452149",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "1.20.0" },
            ["1.20.0"] = {
                x86_64 = {
                    url = "https://github.com/kyverno/kyverno/releases/download/v1.20.0/kyverno-cli_v1.20.0_windows_x86_64.zip",
                    sha256 = "8f90ecd540b87252eb6d43702bdf2543f7fd026043b4b28de4540338cf247725",
                },
                aarch64 = {
                    url = "https://github.com/kyverno/kyverno/releases/download/v1.20.0/kyverno-cli_v1.20.0_windows_arm64.zip",
                    sha256 = "16ded7c9e013778974451fcb966e5e16c52c4928fb45bc08e564fdd4cb4f68b9",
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

function installed()
    return payload.present({"kyverno"}) or payload.present({"kyverno.exe"})
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then
        error("kyverno: install_file is empty")
    end

    local dir = pkginfo.install_dir()
    local normalized = archive:gsub("\\", "/")
    local parent = normalized:match("^(.*)/[^/]+$") or "."
    local is_win = normalized:match("%.zip$") ~= nil or os.getenv("OS") == "Windows_NT"
    local exe = is_win and "kyverno.exe" or "kyverno"

    os.tryrm(dir)
    if is_win then
        if os.isfile(archive) then
            payload.unpack{}
        elseif os.isfile(parent .. "/" .. exe) then
            fs.mkdir_p(dir)
            os.mv(parent .. "/" .. exe, dir .. "/" .. exe)
        else
            error("kyverno: neither archive (" .. archive .. ") nor extracted binary exists")
        end
    else
        fs.mkdir_p(dir)
        if os.isfile(archive) then
            system.exec(string.format('tar -xzf "%s" -C "%s"', normalized, dir))
        elseif os.isfile(parent .. "/" .. exe) then
            os.mv(parent .. "/" .. exe, dir .. "/" .. exe)
        else
            error("kyverno: neither archive (" .. archive .. ") nor extracted binary exists")
        end
        if os.isfile(dir .. "/" .. exe) then
            system.exec(string.format('chmod +x "%s"', dir .. "/" .. exe))
        end
    end

    payload.require({exe})
    return true
end

function config()
    xvm.add("kyverno", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("kyverno")
    return true
end
