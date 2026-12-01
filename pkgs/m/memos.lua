-- The official release archives are flat and contain the server binary only.
-- SHA256 values are from upstream checksums.txt and GitHub release digests.
-- This package installs a command only; it does not register or start a service.
package = {
    spec = "2",
    name = "memos",
    description = "Self-hosted note-taking server with a personal timeline",
    homepage = "https://usememos.com",
    repo = "https://github.com/usememos/memos",
    docs = "https://usememos.com/docs/deploy/binary",
    authors = {"Memos Team"},
    maintainers = {"usememos"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "productivity", "self-hosted"},
    keywords = {"memos", "notes", "markdown", "self-hosted"},
    programs = {"memos"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/usememos/memos/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/usememos/memos/releases/download/${tag}/memos_${version}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/usememos/memos/releases/download/${tag}/memos_${version}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/usememos/memos/releases/download/${tag}/memos_${version}_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/usememos/memos/releases/download/${tag}/memos_${version}_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/usememos/memos/releases/download/${tag}/memos_${version}_windows_amd64.zip",
                        aarch64 = "https://github.com/usememos/memos/releases/download/${tag}/memos_${version}_windows_arm64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/usememos/memos/releases/download/${version}/memos_${version}_linux_${arch_alias}.tar.gz",
            latest = { ref = "26.11.3" },
            ["26.11.3"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "971f68a2ecd5ab97a42d058deec8b2e91a52eb43de7d3128b16b7b04fa5b5590",
                    aarch64 = "96a31f7a22a30b2a1164b3242467fdc1c2f21b0342599b5337b91729a04793e1",
                },
            },
        },
        macosx = {
            source = "https://github.com/usememos/memos/releases/download/${version}/memos_${version}_darwin_${arch_alias}.tar.gz",
            latest = { ref = "26.11.3" },
            ["26.11.3"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "086612418537586ee8cecab1f3c162a4c2d6c889b5b9fbfbc0ab780a060fb53d",
                    aarch64 = "bfb9a69d71b109bac9d5f4f5240dfe3610ddf35fff02f8fdcceceb0ddaf4d458",
                },
            },
        },
        windows = {
            source = "https://github.com/usememos/memos/releases/download/${version}/memos_${version}_windows_${arch_alias}.zip",
            latest = { ref = "26.11.3" },
            ["26.11.3"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e888cedcaa5460f02f9c5c829ca39a7fdac38459a487360f0c0293bdd64150b1",
                    aarch64 = "51be390f6f8ea0a84ded265933156480ab8b410856063218ca336d92351531f0",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.system")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")


function installed()
    return payload.present { "memos" } or payload.present { "memos.exe" }
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local dir = pkginfo.install_dir()
    local windows = archive:match("%.zip$") ~= nil
    local exe = windows and "memos.exe" or "memos"
    if windows then
        payload.unpack {}
    else
        local parent = archive:match("^(.*)/[^/]+$") or "."
        local source = parent .. "/memos"
        if not os.isfile(source) then
            error("memos: missing extracted executable " .. source)
        end
        os.tryrm(dir)
        fs.mkdir_p(dir)
        os.mv(source, dir .. "/memos")
        system.exec(string.format('chmod +x "%s/memos"', dir))
    end
    return payload.require { exe }
end

function config()
    xvm.add("memos")
    return true
end

function uninstall()
    xvm.remove("memos")
    return true
end
