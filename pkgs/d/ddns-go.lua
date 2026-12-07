-- Official v6.18.0 archives are flat: executable, LICENSE and both READMEs.
-- Both Linux ELFs are static; Windows imports only kernel32.dll; macOS uses
-- OS-provided libraries/frameworks. No managed runtime dependency is needed.
-- Service installation, automatic startup and provider configuration are opt-in
-- upstream CLI operations, never package lifecycle actions.
package = {
    spec = "2",
    name = "ddns-go",
    description = "Dynamic DNS client with a web interface and multiple DNS providers",
    homepage = "https://github.com/jeessy2/ddns-go",
    repo = "https://github.com/jeessy2/ddns-go",
    docs = "https://github.com/jeessy2/ddns-go/blob/master/README_EN.md",
    maintainers = {"jeessy2"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "tools"},
    keywords = {"ddns", "dns", "dynamic-dns"},
    programs = {"ddns-go"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/jeessy2/ddns-go/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/jeessy2/ddns-go/releases/download/${tag}/ddns-go_${version}_linux_x86_64.tar.gz",
                            aarch64 = "https://github.com/jeessy2/ddns-go/releases/download/${tag}/ddns-go_${version}_linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/jeessy2/ddns-go/releases/download/${tag}/ddns-go_${version}_darwin_x86_64.tar.gz",
                            aarch64 = "https://github.com/jeessy2/ddns-go/releases/download/${tag}/ddns-go_${version}_darwin_arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/jeessy2/ddns-go/releases/download/${tag}/ddns-go_${version}_windows_x86_64.zip",
                            aarch64 = "https://github.com/jeessy2/ddns-go/releases/download/${tag}/ddns-go_${version}_windows_arm64.zip",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/jeessy2/ddns-go/releases/download/v${version}/ddns-go_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "6.18.0" },
            ["6.18.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e675f829a0fb85774ff6040f14b982cb78a8bbd8c3cbe5099cbdaf2615af98a2",
                    aarch64 = "a5ffd3e136aea3b213ef432791fea85e91df6b27af0ff5ce3d0eae3e954d32d4",
                },
            },
        },
        macosx = {
            source = "https://github.com/jeessy2/ddns-go/releases/download/v${version}/ddns-go_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "6.18.0" },
            ["6.18.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "ddfaf36d0395445584c3dfda748d17352a6472792f3ec838db97e293388de479",
                    aarch64 = "6253dc34cd994d5154a5f68fff2f523d93a6294509bb21de48df7eb03f0725b5",
                },
            },
        },
        windows = {
            source = "https://github.com/jeessy2/ddns-go/releases/download/v${version}/ddns-go_${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "6.18.0" },
            ["6.18.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "871ebbb85c8ef0f8ce0fbd285c76a73eea3757b52759ce696e44d0cf08af715d",
                    aarch64 = "e88c40a3e337951c82894eabb6b79165b5cf8ff5182baef1432003de39598a9a",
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
    local exe = pkginfo.platform() == "windows" and "ddns-go.exe" or "ddns-go"
    return { exe, "LICENSE", "README.md", "README_EN.md" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    if pkginfo.platform() == "windows" then
        payload.unpack{}
    else
        -- Flat tarballs must land in this package, not the shared runtime dir.
        os.tryrm(dir)
        fs.mkdir_p(dir)
        shell.exec({ "tar", "-xzf", archive, "-C", dir })
        shell.exec({ "chmod", "+x", dir .. "/ddns-go" })
    end
    payload.require(required_files())
    return true
end

function config()
    xvm.add("ddns-go", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("ddns-go")
    return true
end
