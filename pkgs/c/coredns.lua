-- CoreDNS command-line package. Release archives contain one flat executable:
-- `coredns` on Linux/macOS and `coredns.exe` on Windows. v1.15.0 assets
-- and upstream .sha256 sidecars were downloaded and checked; each archive was
-- inspected to confirm the flat layout.
--
-- Updates are intentionally manual: upstream also publishes Linux targets
-- outside this index's x86_64/aarch64 matrix, so each release needs a fresh
-- platform/asset/hash/layout review before changing the supported resources.

package = {
    spec = "2",

    name = "coredns",
    description = "Plugin-based DNS server",
    homepage = "https://coredns.io/",
    authors = {"CoreDNS authors and contributors"},
    maintainers = {"coredns"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/coredns/coredns",
    docs = "https://coredns.io/manual/toc/",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "server", "tools"},
    keywords = {"coredns", "dns", "server", "resolver", "plugins"},

    programs = {"coredns"},
    xvm_enable = true,

    xpm = {
        linux = {
            source = "https://github.com/coredns/coredns/releases/download/v${version}/coredns_${version}_linux_${arch_alias}.tgz",
            ["latest"] = { ref = "1.15.0" },
            ["1.15.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "2495c5b8f3fab6d0a336c397f1227b75406d86e6ec7125744a29df9e936ab8cd",
                    aarch64 = "73a5bf107c9791d57741ccd59ad138ab00bcd5bb3f62e2e28c999f5c047334a4",
                },
            },
        },
        macosx = {
            source = "https://github.com/coredns/coredns/releases/download/v${version}/coredns_${version}_darwin_${arch_alias}.tgz",
            ["latest"] = { ref = "1.15.0" },
            ["1.15.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "bfafe4fb4dceefee74473b48db74cc449a46036af938c9cf5bc2b292a331dade",
                    aarch64 = "fd2836620676aa0c86f003e4ac7eebe0caa89eba6b0ca9ee82242ec39237eb4c",
                },
            },
        },
        windows = {
            source = "https://github.com/coredns/coredns/releases/download/v${version}/coredns_${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "1.15.0" },
            ["1.15.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "873a0a73edba0930c05ec58f4c62cf1e6d19a4564a38e7914bd305e15912f52b",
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
    local dir = pkginfo.install_dir()
    return os.isfile(dir .. "/coredns") or os.isfile(dir .. "/coredns.exe")
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    local dir = pkginfo.install_dir()
    local is_windows = archive:match("%.zip$") ~= nil
    local binary = is_windows and "coredns.exe" or "coredns"

    if is_windows then
        payload.unpack{}
    else
        local normalized = archive:gsub("\\", "/")
        local parent = normalized:match("^(.*)/[^/]+$") or "."
        local source = parent .. "/" .. binary
        if not os.isfile(source) then
            error("CoreDNS executable not found in extraction directory: " .. source)
        end

        os.tryrm(dir)
        fs.mkdir_p(dir)
        os.mv(source, dir .. "/" .. binary)
        system.exec(string.format([[chmod +x "%s"]], dir .. "/" .. binary))
    end

    payload.require{binary}
    return true
end

function config()
    xvm.add("coredns", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("coredns")
    return true
end
