package = {
    spec = "2",
    name = "kubescape",
    description = "Kubernetes security posture scanner for clusters and configuration files",
    homepage = "https://kubescape.io/",
    authors = {"Kubescape contributors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/kubescape/kubescape",
    docs = "https://kubescape.io/docs/",
    ci = { mirror = true },

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"security", "kubernetes", "devops", "cli"},
    keywords = {"kubescape", "kubernetes", "security", "k8s", "CIS"},
    programs = {"kubescape"},
    xvm_enable = true,

    xpm = {
        linux = {
            source = "https://github.com/kubescape/kubescape/releases/download/v${version}/kubescape_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "4.0.21" },
            ["4.0.21"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "f901b27b3143441eff8a1c57216794b0765df6e322fd62fb82f81c1c314086ae",
                    aarch64 = "ebb3e2793c7e5a42c3fceff17b9541e4046fa5cd914c4a5fc6c15f42034de039",
                },
            },
        },
        macosx = {
            source = "https://github.com/kubescape/kubescape/releases/download/v${version}/kubescape_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "4.0.21" },
            ["4.0.21"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e7a2e5db699e098a72a6ba4fce1435c70d722141d540d00e2ccdff3494243983",
                    aarch64 = "cf9ff1364050923a98377a750436abff5bea41f3d6293593bbbddb1e0f4fa011",
                },
            },
        },
        windows = {
            source = "https://github.com/kubescape/kubescape/releases/download/v${version}/kubescape_${version}_windows_${arch_alias}.tar.gz",
            ["latest"] = { ref = "4.0.21" },
            ["4.0.21"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "eb69559b8557effe6d339c99d32fbef26f5dbc32835c7a000ec60ad16ebb4130",
                    aarch64 = "66caacd9eec9039f442f1004a10b63d6280c90ea8d30e111ef13e566700b9476",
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
import("xim.pkgindex.winpath")

function installed()
    return payload.present({"kubescape"}) or payload.present({"kubescape.exe"})
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then
        error("kubescape: install_file is empty")
    end

    local dir = pkginfo.install_dir()
    local normalized = archive:gsub("\\", "/")
    local is_windows = normalized:match("_windows_") ~= nil or os.getenv("OS") == "Windows_NT"
    local executable = is_windows and "kubescape.exe" or "kubescape"

    os.tryrm(dir)
    if is_windows then
        local sysroot = winpath.native(os.getenv("SystemRoot") or "C:/Windows"):gsub("\\+$", "")
        local systar = sysroot .. "\\System32\\tar.exe"
        fs.mkdir_p(dir)
        system.exec(string.format('"%s" -xzf "%s" -C "%s"', systar, winpath.native(archive), winpath.native(dir)))
    else
        fs.mkdir_p(dir)
        system.exec(string.format('tar -xzf "%s" -C "%s"', normalized, dir))
    end
    payload.require({executable})
    return true
end

function config()
    xvm.add("kubescape", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("kubescape")
    return true
end
