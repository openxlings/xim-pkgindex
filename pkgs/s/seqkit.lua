-- Official flat tarballs contain only seqkit (seqkit.exe on Windows).
-- SHA256 values are computed from the upstream v2.14.0 release bytes;
-- upstream's .md5.txt sidecars are not SHA256 checksums.
package = {
    spec = "2",
    name = "seqkit",
    description = "Fast cross-platform toolkit for FASTA and FASTQ manipulation",
    homepage = "https://bioinf.shenwei.me/seqkit/",
    repo = "https://github.com/shenwei356/seqkit",
    docs = "https://bioinf.shenwei.me/seqkit/usage/",
    authors = {"Wei Shen and contributors"},
    maintainers = {"shenwei356"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "science"},
    keywords = {"bioinformatics", "fasta", "fastq", "sequence"},
    programs = {"seqkit"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/shenwei356/seqkit/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/shenwei356/seqkit/releases/download/${tag}/seqkit_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/shenwei356/seqkit/releases/download/${tag}/seqkit_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/shenwei356/seqkit/releases/download/${tag}/seqkit_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/shenwei356/seqkit/releases/download/${tag}/seqkit_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/shenwei356/seqkit/releases/download/${tag}/seqkit_windows_amd64.exe.tar.gz",
                        aarch64 = "https://github.com/shenwei356/seqkit/releases/download/${tag}/seqkit_windows_arm64.exe.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/shenwei356/seqkit/releases/download/v${version}/seqkit_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.14.0" },
            ["2.14.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "3d664ffb48438d1fbd3f3cfc060c71d00368a26435f1c876944aea7fcdff86b5",
                    aarch64 = "f0f68f3b595c9fa2ef7185a93a6f16a83d7411f9027318e8987031b8646d56bf",
                },
            },
        },
        macosx = {
            source = "https://github.com/shenwei356/seqkit/releases/download/v${version}/seqkit_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.14.0" },
            ["2.14.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "1187a538c2afc99b1d7e559ac094669319f3fbc3edf266fb74902637c3d913c7",
                    aarch64 = "7b3a6a7c9be07a06c5b308d1aad769c09762b36b387690eed8b91b00d01503b7",
                },
            },
        },
        windows = {
            source = "https://github.com/shenwei356/seqkit/releases/download/v${version}/seqkit_windows_${arch_alias}.exe.tar.gz",
            ["latest"] = { ref = "2.14.0" },
            ["2.14.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "f4501cff43292059d8a49b93289a365cd433626cac6d5a704541f080ad56773f",
                    aarch64 = "fa1af4b48bd49d2dc0ad1f9f603b298651616d0634f81138c5afc1dcdf5e0078",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

function installed()
    return payload.present({"seqkit"}) or payload.present({"seqkit.exe"})
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local parent = archive:match("^(.*)/[^/]+$") or "."
    local exe = archive:match("%.exe%.tar%.gz$") and "seqkit.exe" or "seqkit"
    local dir = pkginfo.install_dir()
    fs.mkdir_p(dir)
    os.mv(parent .. "/" .. exe, dir .. "/" .. exe)
    payload.require({exe})
    return true
end

function config()
    xvm.add("seqkit", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("seqkit")
    return true
end
