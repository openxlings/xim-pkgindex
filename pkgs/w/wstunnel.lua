-- Official v11.1.0 tarballs are flat: LICENSE, README.md and wstunnel[.exe].
-- SHA256 values match the release's checksums.txt and GitHub asset digests.
-- Linux x64 is static PIE (no PT_INTERP/DT_NEEDED); ARM64 is fully static.
-- Windows imports VCRUNTIME140.dll: deploy xim:vcruntime app-locally. Upstream
-- Windows ARM64 also needs it, but the runtime provider currently supports x64 only.
package = {
    spec = "2",
    name = "wstunnel",
    description = "Tunnel TCP and UDP traffic over WebSocket, HTTP/2 or WebTransport",
    homepage = "https://wstunnel.erebe.dev/",
    authors = {"Romain Gerard"},
    licenses = {"BSD-3-Clause"},
    repo = "https://github.com/erebe/wstunnel",
    docs = "https://github.com/erebe/wstunnel#readme",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "network"},
    keywords = {"wstunnel", "websocket", "http2", "webtransport", "tunnel", "proxy"},
    programs = {"wstunnel"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/erebe/wstunnel/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/erebe/wstunnel/releases/download/${tag}/wstunnel_${version}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/erebe/wstunnel/releases/download/${tag}/wstunnel_${version}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/erebe/wstunnel/releases/download/${tag}/wstunnel_${version}_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/erebe/wstunnel/releases/download/${tag}/wstunnel_${version}_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/erebe/wstunnel/releases/download/${tag}/wstunnel_${version}_windows_amd64.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/erebe/wstunnel/releases/download/v${version}/wstunnel_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "11.1.0" },
            ["11.1.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "512edf4e7bb64fc133522220123514868fae75b5bae4124b53e396787276aa23",
                    aarch64 = "148895f957a68be39e2b65d28c5f2065b9c58c4a0cfd48c560b2b3267f398464",
                },
            },
        },
        macosx = {
            source = "https://github.com/erebe/wstunnel/releases/download/v${version}/wstunnel_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "11.1.0" },
            ["11.1.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "68bf470b58f6cb7d3dcd96deb42fb5676b8810ef7751a53f7d9e3f8178a1d085",
                    aarch64 = "87fc0d68563248729c8c45359e5a7501041990145850c43c23a96e51656c2880",
                },
            },
        },
        windows = {
            deps = { runtime = {"xim:vcruntime"} },
            source = "https://github.com/erebe/wstunnel/releases/download/v${version}/wstunnel_${version}_windows_amd64.tar.gz",
            ["latest"] = { ref = "11.1.0" },
            ["11.1.0"] = { sha256 = {
                x86_64 = "b271d076fbba92fe3d8c9b7612bf17f4ac905d68614a6c40debd73107883d75e",
            } },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")
import("xim.pkgindex.winpath")

local function required_files()
    local windows = tostring(pkginfo.install_file()):lower():match("_windows_")
    local files = {windows and "wstunnel.exe" or "wstunnel", "LICENSE", "README.md"}
    if windows then
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                           "wstunnel: xim:vcruntime payload directory is missing")
        local runtime_files = fs.files(crt .. "/bin")
        assert(#runtime_files > 0, "wstunnel: xim:vcruntime file inventory is empty")
        for _, src in ipairs(runtime_files) do
            assert(os.isfile(src), "wstunnel: runtime provider file is missing: " .. src)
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
    local archive = tostring(pkginfo.install_file())
    -- Extract this archive, not files left by other flat archives in runtimedir.
    os.tryrm(dir)
    fs.mkdir_p(dir)
    if runtime_files then
        local root = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
        local tar = root .. "\\System32\\tar.exe"
        -- exec-quoting-ok: cmd.exe requires the system executable's first token unquoted
        system.exec(tar .. " -xzf " .. shell.quote(winpath.native(archive))
                    .. " -C " .. shell.quote(winpath.native(dir)))
        for i, src in ipairs(runtime_files) do
            os.cp(src, dir .. "/" .. files[i + 3])
        end
    else
        shell.exec({"tar", "-xzf", archive, "-C", dir})
        shell.exec({"chmod", "+x", dir .. "/wstunnel"})
    end
    return payload.require(files)
end

function config()
    xvm.add("wstunnel", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("wstunnel")
    return true
end
