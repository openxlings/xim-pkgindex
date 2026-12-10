-- Fortio's official v1.77.0 portable bundles: Linux amd64/arm64 and Windows
-- amd64 only (no macOS or Windows arm64 bundle is published).
-- SHA256s verified against GitHub release asset digests and downloaded bytes.
-- Linux archives contain usr/bin/fortio and its man page; Windows is flat.
-- UI templates, JavaScript, CSS and images are embedded in the Go executable
-- (upstream ui/uihandler.go). Linux ELFs are static; Windows imports kernel32.
package = {
    spec = "2",
    name = "fortio",
    description = "HTTP, gRPC, TCP and UDP load testing with latency histograms and a web UI",
    homepage = "https://fortio.org/",
    maintainers = { "https://github.com/fortio/fortio/graphs/contributors" },
    licenses = { "Apache-2.0" },
    repo = "https://github.com/fortio/fortio",
    docs = "https://github.com/fortio/fortio#readme",
    ci = { mirror = true },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "network" },
    keywords = { "fortio", "load-testing", "http", "grpc", "benchmark" },
    programs = { "fortio" },
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/fortio/fortio/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/fortio/fortio/releases/download/${tag}/fortio-linux_amd64-${version}.tgz",
                            aarch64 = "https://github.com/fortio/fortio/releases/download/${tag}/fortio-linux_arm64-${version}.tgz",
                        },
                        windows = {
                            x86_64 = "https://github.com/fortio/fortio/releases/download/${tag}/fortio_win_${version}.zip",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/fortio/fortio/releases/download/v${version}/fortio-linux_${arch_alias}-${version}.tgz",
            ["latest"] = { ref = "1.77.0" },
            ["1.77.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "30f126c7107efe90056b8343bf1db1e32e59c8fcd982e0383605e2fdf6de98d7",
                    aarch64 = "ee441a3e9070db49e8bab6416f87a1030fe4f2d267ea2dc0eae4c2a7345bb4a1",
                },
            },
        },
        windows = {
            source = "https://github.com/fortio/fortio/releases/download/v${version}/fortio_win_${version}.zip",
            ["latest"] = { ref = "1.77.0" },
            ["1.77.0"] = {
                sha256 = {
                    x86_64 = "c42aed51283836688fac82c305142e5187975e5b9d35606fad98ee0cd40ae61d",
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

local function required_files(is_windows)
    if is_windows then return { "fortio.exe" } end
    return { "usr/bin/fortio", "usr/share/man/man1/fortio.1" }
end

function installed()
    return payload.present(required_files(false)) or payload.present(required_files(true))
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    local is_windows = archive:match("%.zip$") ~= nil
    local dir = pkginfo.install_dir()
    if is_windows then
        payload.unpack{}
    else
        if not os.isfile(archive) then error("fortio: archive not found: " .. archive) end
        os.tryrm(dir)
        fs.mkdir_p(dir)
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
        system.exec(string.format('chmod +x "%s"', dir .. "/usr/bin/fortio"))
    end
    payload.require(required_files(is_windows))
    return true
end

function config()
    local dir = pkginfo.install_dir()
    local bindir = os.isfile(dir .. "/fortio.exe") and dir or dir .. "/usr/bin"
    xvm.add("fortio", { bindir = bindir })
    return true
end

function uninstall()
    xvm.remove("fortio")
    return true
end
