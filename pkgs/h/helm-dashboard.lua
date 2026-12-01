-- Helm Dashboard: standalone UI for inspecting Helm releases and Kubernetes resources.
-- Verified against the official v2.1.4 release checksums and downloaded archives.
-- Standalone binary does not require Helm or kubectl (upstream README); it
-- connects to Kubernetes only when explicitly started by the user.
package = {
    spec = "2",
    name = "helm-dashboard",
    description = "A standalone UI for viewing and managing Helm releases",
    homepage = "https://github.com/komodorio/helm-dashboard",
    authors = {"Komodor"},
    maintainers = {"https://github.com/komodorio/helm-dashboard/graphs/contributors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/komodorio/helm-dashboard",
    docs = "https://github.com/komodorio/helm-dashboard#readme",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"kubernetes", "devops", "cli", "tools"},
    keywords = {"helm-dashboard", "helm", "kubernetes", "k8s"},

    programs = {"helm-dashboard"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/komodorio/helm-dashboard/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/komodorio/helm-dashboard/releases/download/v${version}/helm-dashboard_${version}_Linux_x86_64.tar.gz",
                            aarch64 = "https://github.com/komodorio/helm-dashboard/releases/download/v${version}/helm-dashboard_${version}_Linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/komodorio/helm-dashboard/releases/download/v${version}/helm-dashboard_${version}_Darwin_x86_64.tar.gz",
                            aarch64 = "https://github.com/komodorio/helm-dashboard/releases/download/v${version}/helm-dashboard_${version}_Darwin_arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/komodorio/helm-dashboard/releases/download/v${version}/helm-dashboard_${version}_windows_x86_64.tar.gz",
                        },
                    },
                    required = true,
                },
            },
        },
    },

    xpm = {
        linux = {
            ["latest"] = { ref = "2.1.4" },
            ["2.1.4"] = {
                x86_64 = {
                    url = "https://github.com/komodorio/helm-dashboard/releases/download/v2.1.4/helm-dashboard_2.1.4_Linux_x86_64.tar.gz",
                    sha256 = "f501875282d419a3bb09415b6d059d1c86b89936ad1feb8c30dfd27f6c82e05d",
                },
                aarch64 = {
                    url = "https://github.com/komodorio/helm-dashboard/releases/download/v2.1.4/helm-dashboard_2.1.4_Linux_arm64.tar.gz",
                    sha256 = "2421bdf8754db3033a825ca268c30c1b9276a12b3648b2668da5b0a23dc4cf66",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "2.1.4" },
            ["2.1.4"] = {
                x86_64 = {
                    url = "https://github.com/komodorio/helm-dashboard/releases/download/v2.1.4/helm-dashboard_2.1.4_Darwin_x86_64.tar.gz",
                    sha256 = "0a90b527caa457b24740822c9acae793cecfe30a610c7499315caa7e0b46e816",
                },
                aarch64 = {
                    url = "https://github.com/komodorio/helm-dashboard/releases/download/v2.1.4/helm-dashboard_2.1.4_Darwin_arm64.tar.gz",
                    sha256 = "e21f51d41d8be111754eea9d0f719b81a46a43100994c737805d2c7baa0ecb3c",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "2.1.4" },
            ["2.1.4"] = {
                x86_64 = {
                    url = "https://github.com/komodorio/helm-dashboard/releases/download/v2.1.4/helm-dashboard_2.1.4_windows_x86_64.tar.gz",
                    sha256 = "6d736671fe679c44b41c92c2be7a95329234e269755153541ab6f1ee4c66fa9a",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.winpath")

local function is_windows_archive(archive)
    return archive:gsub("\\", "/"):match("_windows_") ~= nil
end

local function executable_name(archive)
    return is_windows_archive(archive) and "helm-dashboard.exe" or "helm-dashboard"
end

function installed()
    local dir = pkginfo.install_dir()
    local exe = executable_name(tostring(pkginfo.install_file()))
    return os.isfile(dir .. "/" .. exe) and os.isfile(dir .. "/LICENSE")
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    local exe = executable_name(archive)
    os.tryrm(dir)
    fs.mkdir_p(dir)

    if is_windows_archive(archive) then
        local sysroot = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
        local systar = sysroot .. "\\System32\\tar.exe"
        -- exec-quoting-ok: the first token is the system's tar.exe, which cmd.exe must see unquoted.
        system.exec(string.format('%s -xf "%s" -C "%s"', systar,
            winpath.native(archive), winpath.native(dir)))
    else
        system.exec(string.format('tar -xf "%s" -C "%s"', archive, dir))
        system.exec(string.format('chmod +x "%s"', dir .. "/" .. exe))
    end

    if not os.isfile(dir .. "/" .. exe) then
        error("helm-dashboard: executable missing after extraction: " .. exe)
    end
    if not os.isfile(dir .. "/LICENSE") then
        error("helm-dashboard: LICENSE missing after extraction")
    end
    return true
end

function config()
    xvm.add("helm-dashboard", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("helm-dashboard")
    return true
end
