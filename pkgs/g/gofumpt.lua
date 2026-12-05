-- Official raw executables, not archives; installed under the stable CLI name.
-- Release asset SHA256 digests are checked against the downloaded bytes.
-- Linux amd64/arm64 are static Go binaries: no runtime Go toolchain or libc.
package = {
    spec = "2",
    name = "gofumpt",
    description = "A stricter gofmt for consistently formatting Go source code",
    type = "package",
    licenses = { "BSD-3-Clause" },
    repo = "https://github.com/mvdan/gofumpt",
    homepage = "https://github.com/mvdan/gofumpt",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "development", "tools" },
    keywords = { "go", "formatter", "gofmt" },
    programs = { "gofumpt" },
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/mvdan/gofumpt/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/mvdan/gofumpt/releases/download/${tag}/gofumpt_${tag}_linux_amd64",
                        aarch64 = "https://github.com/mvdan/gofumpt/releases/download/${tag}/gofumpt_${tag}_linux_arm64",
                    },
                    macosx = {
                        x86_64 = "https://github.com/mvdan/gofumpt/releases/download/${tag}/gofumpt_${tag}_darwin_amd64",
                        aarch64 = "https://github.com/mvdan/gofumpt/releases/download/${tag}/gofumpt_${tag}_darwin_arm64",
                    },
                    windows = {
                        x86_64 = "https://github.com/mvdan/gofumpt/releases/download/${tag}/gofumpt_${tag}_windows_amd64.exe",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/mvdan/gofumpt/releases/download/v${version}/gofumpt_v${version}_linux_${arch_alias}",
            ["latest"] = { ref = "0.12.0" },
            ["0.12.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "3bc4fcad497439918f5f56d4987de4709a99da0a355e6bec13a7278532b01d38",
                    aarch64 = "4322f081241ab0618356aa5921a8c110e4c7acfc17175cc15dc57b2f4a4b652d",
                },
            },
        },
        macosx = {
            source = "https://github.com/mvdan/gofumpt/releases/download/v${version}/gofumpt_v${version}_darwin_${arch_alias}",
            ["latest"] = { ref = "0.12.0" },
            ["0.12.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "1d3626892a321aca96a891696eaecb8f68e69e90582c2b55672d5ca210fd5fa8",
                    aarch64 = "1a3e325b956ed12c21031d9e13382bd51a4fabb57de8d40428819b9583c3cfb9",
                },
            },
        },
        windows = {
            -- Upstream v0.12.0 does not publish a Windows ARM64 executable.
            source = "https://github.com/mvdan/gofumpt/releases/download/v${version}/gofumpt_v${version}_windows_${arch_alias}.exe",
            ["latest"] = { ref = "0.12.0" },
            ["0.12.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "66bd679908b64864fc85417e7ea01148774b477364b9a02ab1c194333a55c997",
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
    return payload.present{ "gofumpt" } or payload.present{ "gofumpt.exe" }
end

function install()
    local source = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    local exe = source:lower():match("%.exe$") and "gofumpt.exe" or "gofumpt"
    if not os.isfile(source) then
        error("gofumpt: downloaded executable is missing: " .. source)
    end
    os.tryrm(dir)
    fs.mkdir_p(dir)
    local target = dir .. "/" .. exe
    os.cp(source, target)
    if exe == "gofumpt" then
        system.exec(string.format('chmod +x "%s"', target))
    end
    payload.require{ exe }
    return true
end

function config()
    xvm.add("gofumpt", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("gofumpt")
    return true
end
