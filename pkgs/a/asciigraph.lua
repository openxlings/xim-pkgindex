-- Official flat archives contain asciigraph[.exe], LICENSE and README.md.
-- SHA256 values match GitHub release asset digests and downloaded archives;
-- all archives also passed the upstream v0.10.0 SHA512 checksum manifest.
-- The CLI has no version flag: xlings tracks its release version instead.
package = {
    spec = "2",
    name = "asciigraph",
    description = "Render lightweight ASCII line graphs from standard input",
    homepage = "https://github.com/guptarohit/asciigraph",
    repo = "https://github.com/guptarohit/asciigraph",
    docs = "https://github.com/guptarohit/asciigraph#readme",
    authors = { "guptarohit" },
    licenses = { "BSD-3-Clause" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "cli" },
    keywords = { "graph", "plot", "ascii", "stdin" },
    programs = { "asciigraph" },
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/guptarohit/asciigraph/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/guptarohit/asciigraph/releases/download/${tag}/asciigraph_${version}_Linux_x86_64.tar.gz",
                        aarch64 = "https://github.com/guptarohit/asciigraph/releases/download/${tag}/asciigraph_${version}_Linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/guptarohit/asciigraph/releases/download/${tag}/asciigraph_${version}_Darwin_x86_64.tar.gz",
                        aarch64 = "https://github.com/guptarohit/asciigraph/releases/download/${tag}/asciigraph_${version}_Darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/guptarohit/asciigraph/releases/download/${tag}/asciigraph_${version}_Windows_x86_64.zip",
                        aarch64 = "https://github.com/guptarohit/asciigraph/releases/download/${tag}/asciigraph_${version}_Windows_arm64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/guptarohit/asciigraph/releases/download/v${version}/asciigraph_${version}_Linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.10.0" },
            ["0.10.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "c5ab53fa975a6c843b183ec401f322e20908ca502400f9726c3b07ca48f05b85",
                    aarch64 = "ca5772034c8a831b491b7fd09a931377e7e1b0820b51335603051fcabab95bd1",
                },
            },
        },
        macosx = {
            source = "https://github.com/guptarohit/asciigraph/releases/download/v${version}/asciigraph_${version}_Darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.10.0" },
            ["0.10.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "f41baf36496fa25865746b010b278792a30cdba6c5c604551a849088cc6108ac",
                    aarch64 = "f514c349826cfb4f2944426ae2517385d167779a75a2bea70209b632df4a246b",
                },
            },
        },
        windows = {
            source = "https://github.com/guptarohit/asciigraph/releases/download/v${version}/asciigraph_${version}_Windows_${arch_alias}.zip",
            ["latest"] = { ref = "0.10.0" },
            ["0.10.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "17a4b5dc1f9af3332395363095a2702054c26b2db1d0fb31e55ad76c91860bbd",
                    aarch64 = "842cff8ec1aa6c176e388d44743bdc6dafff3c6c99f178bd9a3cf4565a03c836",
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

local function required_files(exe)
    return { exe, "LICENSE", "README.md" }
end

function installed()
    return payload.present(required_files("asciigraph"))
        or payload.present(required_files("asciigraph.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    local windows = archive:match("%.zip$") ~= nil
    local exe = windows and "asciigraph.exe" or "asciigraph"
    -- Extract only this archive, never the shared flat download directory.
    if windows then
        payload.unpack{}
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
    end
    payload.require(required_files(exe))
    return true
end

function config()
    xvm.add("asciigraph", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("asciigraph")
    return true
end
