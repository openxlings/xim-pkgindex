-- nnn 5.3 is published as one official Linux binary: a statically linked
-- x86_64 musl build. No release assets exist for the other desktop platforms
-- or Linux aarch64; do not infer coverage from the source archive.
package = {
    spec = "2",
    name = "nnn",
    description = "Fast terminal file manager with offline directory browsing",
    type = "package",
    licenses = { "BSD-2-Clause" },
    repo = "https://github.com/jarun/nnn",
    archs = { "x86_64" },
    status = "stable",
    programs = { "nnn" },
    xvm_enable = true,
    ci = { mirror = true },


    xpm = {
        linux = {
            source = "https://github.com/jarun/nnn/releases/download/v${version}/${name}-musl-static-${version}.${arch}.tar.gz",
            ["latest"] = { ref = "5.3" },
            ["5.3"] = {
                sha256 = { x86_64 = "ba36a4013f6bea3150e27c6ecfd550ce77abb6c90d6aa376466ec60d17ac3345" },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

function installed()
    return payload.present({ "nnn" })
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then error("nnn: install_file is empty") end

    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    shell.exec({ "tar", "-xzf", archive, "-C", dir })

    local unpacked = path.join(dir, "nnn-musl-static")
    local executable = path.join(dir, "nnn")
    if not os.isfile(unpacked) then
        error("nnn: release archive did not contain nnn-musl-static")
    end
    os.mv(unpacked, executable)
    shell.exec({ "chmod", "+x", executable })
    return payload.require({ "nnn" })
end

function config()
    xvm.add("nnn", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("nnn")
    return true
end
