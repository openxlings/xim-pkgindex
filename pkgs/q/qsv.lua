-- Official 29.0.0 ZIPs are flat. Preserve their licenses, notices and contents.
-- Linux musl qsv/qsvlite are static; musl has fewer optional features than GNU.
-- Upstream's x86_64 qsv builds require an x86-64-v3 (AVX2-capable) CPU.
-- macOS ARM64 imports only system libraries/frameworks. Windows x64 MSVC
-- needs the app-local Visual C++ runtime. Windows ARM64 is omitted because
-- that provider is x64-only; the dependency contract is platform-wide.
-- SHA256s match downloaded archives and GitHub's official asset digests.
package = {
    spec = "2",
    name = "qsv",
    description = "Fast command-line CSV indexing, selection, filtering and analysis",
    homepage = "https://qsv.dathere.com",
    authors = {"Joel Natividad", "datHere"},
    licenses = {"MIT"},
    repo = "https://github.com/dathere/qsv",
    docs = "https://github.com/dathere/qsv/wiki",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "data"},
    keywords = {"qsv", "csv", "filter", "statistics"},
    programs = {"qsv", "qsvlite"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/dathere/qsv/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/dathere/qsv/releases/download/${tag}/qsv-${version}-x86_64-unknown-linux-musl.zip",
                        aarch64 = "https://github.com/dathere/qsv/releases/download/${tag}/qsv-${version}-aarch64-unknown-linux-musl.zip",
                    },
                    macosx = {
                        aarch64 = "https://github.com/dathere/qsv/releases/download/${tag}/qsv-${version}-aarch64-apple-darwin.zip",
                    },
                    windows = {
                        x86_64 = "https://github.com/dathere/qsv/releases/download/${tag}/qsv-${version}-x86_64-pc-windows-msvc.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/dathere/qsv/releases/download/${version}/qsv-${version}-${arch}-unknown-linux-musl.zip",
            ["latest"] = { ref = "29.0.0" },
            ["29.0.0"] = { sha256 = {
                x86_64 = "20439caaa82be28373051b70da2dc259d74b21b9ddc1c38bd1b34cee299cc435",
                aarch64 = "32331cea4d2c013ac5ce066e4fe6f791c312f3472f943f419c713d426bf04313",
            } },
        },
        macosx = {
            source = "https://github.com/dathere/qsv/releases/download/${version}/qsv-${version}-${arch}-apple-darwin.zip",
            ["latest"] = { ref = "29.0.0" },
            ["29.0.0"] = { sha256 = {
                aarch64 = "63a4cfde04eff5168bba3765ebfdcf04c6b8b27002911ccd183f076bef67dd53",
            } },
        },
        windows = {
            deps = { runtime = {"xim:vcruntime"} },
            source = "https://github.com/dathere/qsv/releases/download/${version}/qsv-${version}-${arch}-pc-windows-msvc.zip",
            ["latest"] = { ref = "29.0.0" },
            ["29.0.0"] = { sha256 = {
                x86_64 = "637b6e20428a9483a39f83e48252a627f9ec9d41df4076cc7c30383525c39e56",
            } },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

local function required_files()
    local files = {"COPYING", "LICENSE-MIT", "THIRD_PARTY_NOTICES.md", "README"}
    local windows = tostring(pkginfo.install_file()):match("%-windows%-") ~= nil
    files[#files + 1] = windows and "qsv.exe" or "qsv"
    files[#files + 1] = windows and "qsvlite.exe" or "qsvlite"
    local runtime_files = {}
    if windows then
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                           "qsv: Visual C++ runtime payload is missing")
        runtime_files = fs.files(crt .. "/bin")
        assert(#runtime_files > 0, "qsv: Visual C++ runtime inventory is empty")
        for _, src in ipairs(runtime_files) do
            assert(os.isfile(src), "qsv: missing runtime file: " .. src)
            files[#files + 1] = assert(src:gsub("\\", "/"):match("([^/]+)$"))
        end
    end
    return files, runtime_files
end

function installed()
    return payload.present(required_files())
end

function install()
    local files, runtime_files = required_files()
    local dir = pkginfo.install_dir()
    if tostring(pkginfo.install_file()):match("%-windows%-") then
        payload.unpack{}
        for _, src in ipairs(runtime_files) do
            os.cp(src, dir .. "/" .. assert(src:gsub("\\", "/"):match("([^/]+)$")))
        end
    else
        -- Flat ZIPs must not inherit unrelated files from the shared runtime dir.
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({"unzip", "-q", "-o", pkginfo.install_file(), "-d", dir})
        shell.exec({"chmod", "+x", dir .. "/qsv", dir .. "/qsvlite"})
    end
    return payload.require(files)
end

function config()
    xvm.add("qsv", { bindir = pkginfo.install_dir() })
    xvm.add("qsvlite", { bindir = pkginfo.install_dir(), binding = "qsv@" .. pkginfo.version() })
    return true
end

function uninstall()
    xvm.remove("qsvlite")
    xvm.remove("qsv")
    return true
end
