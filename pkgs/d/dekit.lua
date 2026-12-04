-- Official v0.11.0 archives are flat: dekit[.exe] and LICENSE.
-- Both Linux targets are static musl ELFs; Windows imports VCRUNTIME140.dll.
-- All five archives were checked against upstream SHA256SUMS.
package = {
    spec = "2",
    name = "dekit",
    description = "Process manager for development and production with a terminal UI",
    homepage = "https://dekit.run",
    repo = "https://github.com/pvolok/dekit",
    docs = "https://dekit.run/docs",
    authors = {"Pavel Volokitin"},
    maintainers = {"pvolok"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "tools"},
    keywords = {"dekit", "process-manager", "tasks", "tui"},
    programs = {"dekit"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/pvolok/dekit/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/pvolok/dekit/releases/download/${tag}/dekit-x86_64-unknown-linux-musl.tar.gz",
                            aarch64 = "https://github.com/pvolok/dekit/releases/download/${tag}/dekit-aarch64-unknown-linux-musl.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/pvolok/dekit/releases/download/${tag}/dekit-x86_64-apple-darwin.tar.gz",
                            aarch64 = "https://github.com/pvolok/dekit/releases/download/${tag}/dekit-aarch64-apple-darwin.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/pvolok/dekit/releases/download/${tag}/dekit-x86_64-pc-windows-msvc.zip",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/pvolok/dekit/releases/download/v${version}/dekit-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "0.11.0" },
            ["0.11.0"] = { sha256 = {
                x86_64 = "93a4489d1205eb4186c1e973635fdb78dac2fd85315d26c2d3f2fb51fa5090c1",
                aarch64 = "dd04dea6a55244480ffe9c2c74f5fb644933a3edacbdc2ca1979dcffa9227db0",
            } },
        },
        macosx = {
            source = "https://github.com/pvolok/dekit/releases/download/v${version}/dekit-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "0.11.0" },
            ["0.11.0"] = { sha256 = {
                x86_64 = "e628313868f137bbf6264f1ec80f2c653010ad3a19d6bc66b18d0e811ab57d18",
                aarch64 = "cc507fc9a9651ea856e9fe0c84e5514b09e60852557bdcafbd577dc5340dc3c8",
            } },
        },
        windows = {
            source = "https://github.com/pvolok/dekit/releases/download/v${version}/dekit-${arch}-pc-windows-msvc.zip",
            deps = { runtime = {"xim:vcruntime"} },
            ["latest"] = { ref = "0.11.0" },
            ["0.11.0"] = { sha256 = {
                x86_64 = "ddaf8c8f5f6642701b4c4f733dde5586f1d5ca8f8d6000e69e31172a9fa37d9e",
            } },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

function installed()
    if payload.present({"dekit", "LICENSE"})
        or payload.present({"dekit.exe", "LICENSE", "vcruntime140.dll"}) then
        return pkginfo.version()
    end
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    local windows = archive:match("%.zip$") ~= nil
    local exe = windows and "dekit.exe" or "dekit"
    if windows then
        payload.unpack{}
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                           "dekit: missing xim:vcruntime payload")
        for _, dll in ipairs(fs.files(crt .. "/bin")) do
            os.cp(dll, dir)
        end
        payload.require({"vcruntime140.dll"})
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({"tar", "-xzf", archive, "-C", dir})
        shell.exec({"chmod", "+x", dir .. "/" .. exe})
    end
    payload.require({exe, "LICENSE"})
    return true
end

function config()
    xvm.add("dekit", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("dekit")
    return true
end
