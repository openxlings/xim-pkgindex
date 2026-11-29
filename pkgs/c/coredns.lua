package = {
    spec = "2",
    name = "coredns",
    description = "Flexible DNS server and forwarder that chains plugins",
    homepage = "https://coredns.io",
    repo = "https://github.com/coredns/coredns",
    docs = "https://coredns.io/manual/toc/",
    authors = { "CoreDNS Authors" },
    licenses = { "Apache-2.0" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "network", "server" },
    keywords = { "coredns", "dns", "server", "forwarder" },
    programs = { "coredns" },
    xvm_enable = true,

    xpm = {
        linux = {
            ["latest"] = { ref = "1.15.0" },
            ["1.15.0"] = {
                x86_64 = {
                    url = "https://github.com/coredns/coredns/releases/download/v1.15.0/coredns_1.15.0_linux_amd64.tgz",
                    sha256 = "2495c5b8f3fab6d0a336c397f1227b75406d86e6ec7125744a29df9e936ab8cd",
                },
                aarch64 = {
                    url = "https://github.com/coredns/coredns/releases/download/v1.15.0/coredns_1.15.0_linux_arm64.tgz",
                    sha256 = "73a5bf107c9791d57741ccd59ad138ab00bcd5bb3f62e2e28c999f5c047334a4",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")

function install()
    -- Both upstream archives contain only an executable at the archive root.
    local download_dir = assert(pkginfo.install_file():match("^(.*)[/\\]"),
        "coredns: cannot locate the extracted archive directory")
    local executable = download_dir .. "/coredns"
    assert(os.isfile(executable), "coredns: missing extracted executable")
    local install_dir = pkginfo.install_dir()
    fs.mkdir_p(install_dir)
    os.mv(executable, install_dir .. "/coredns")
    assert(os.isfile(install_dir .. "/coredns"), "coredns: missing installed executable")
    return true
end

function installed()
    return os.isfile(pkginfo.install_dir() .. "/coredns")
end

function config()
    -- Register the standalone server only; users supply their own Corefile.
    -- No daemon is started and no resolver or host service configuration changes.
    xvm.add("coredns", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("coredns")
    return true
end
