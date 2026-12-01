-- Official flat archives, verified against GitHub release asset digests.
-- Linux musl binaries have no PT_INTERP or DT_NEEDED entries.
-- macOS ARM links absent Homebrew dylibs; Windows ARM needs a CRT provider
-- not yet available in this index. Neither unsupported target is advertised.
package = {
    spec = "2",
    name = "termscp",
    description = "Terminal file transfer and explorer supporting SCP, SFTP, FTP, S3, GCS, SMB and WebDAV",
    homepage = "https://termscp.rs",
    repo = "https://github.com/veeso/termscp",
    docs = "https://github.com/veeso/termscp/tree/main/docs/en-US",
    authors = {"Christian Visintin"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "network"},
    keywords = {"termscp", "scp", "sftp", "ftp", "file-transfer", "tui"},
    programs = {"termscp"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/veeso/termscp/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/veeso/termscp/releases/download/${tag}/termscp-${tag}-x86_64-unknown-linux-musl.tar.gz",
                        aarch64 = "https://github.com/veeso/termscp/releases/download/${tag}/termscp-${tag}-aarch64-unknown-linux-musl.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/veeso/termscp/releases/download/${tag}/termscp-${tag}-x86_64-apple-darwin.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/veeso/termscp/releases/download/${tag}/termscp-${tag}-x86_64-pc-windows-msvc.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/veeso/termscp/releases/download/v${version}/termscp-v${version}-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "1.2.3" },
            ["1.2.3"] = {
                sha256 = {
                    x86_64 = "aa8c2c4d2027d35df61ec48dccb7f786475c798890226c2e62700769c8d6586c",
                    aarch64 = "7863bf6213c3e3f38b379012c98179a220c94a929dfcae684885b21788905f1c",
                },
            },
        },
        macosx = {
            source = "https://github.com/veeso/termscp/releases/download/v${version}/termscp-v${version}-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "1.2.3" },
            ["1.2.3"] = {
                sha256 = {
                    x86_64 = "51b2681c0dbba0735cd4f409fbed5a9f419803652aa2957cf169c18449b2bde0",
                },
            },
        },
        windows = {
            source = "https://github.com/veeso/termscp/releases/download/v${version}/termscp-v${version}-${arch}-pc-windows-msvc.zip",
            deps = { runtime = {"xim:vcruntime"} },
            ["latest"] = { ref = "1.2.3" },
            ["1.2.3"] = {
                sha256 = {
                    x86_64 = "1e9b22ab4f64c7c7e8871a8b0843020ef25c3f7f564f7afd50c1d352000cf763",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

local function required_files()
    local windows = tostring(pkginfo.install_file()):lower():match("%.zip$")
    local files = {windows and "termscp.exe" or "termscp"}
    if windows then
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                           "termscp: xim:vcruntime payload directory is missing")
        assert(os.isfile(crt .. "/bin/vcruntime140.dll"),
               "termscp: xim:vcruntime is missing bin/vcruntime140.dll")
        local runtime_files = fs.files(crt .. "/bin")
        for _, src in ipairs(runtime_files) do
            assert(os.isfile(src), "termscp: runtime provider file is missing: " .. src)
            files[#files + 1] = assert(src:gsub("\\", "/"):match("([^/]+)$"))
        end
        return files, runtime_files
    end
    return files
end

function installed()
    return payload.present(required_files())
end

function install()
    local files, runtime_files = required_files()
    local dir = pkginfo.install_dir()
    if runtime_files then
        payload.unpack{}
        for _, src in ipairs(runtime_files) do os.cp(src, dir) end
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({"tar", "-xzf", pkginfo.install_file(), "-C", dir})
        shell.exec({"chmod", "+x", dir .. "/termscp"})
    end
    return payload.require(files)
end

function config()
    xvm.add("termscp", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("termscp")
    return true
end
