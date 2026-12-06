-- Ory Kratos standalone CLI/server, using upstream's default CGO_ENABLED=0
-- build on every platform. Linux x86_64/aarch64 are static ELF binaries with
-- no interpreter or DT_NEEDED entries; Windows imports only kernel32.dll.
-- The default build does not include SQLite/HSM support. The SQLite Linux
-- libmusl flavor needs /lib/ld-musl-*.so.1 and is not a dependency-free binary.
-- PostgreSQL/MySQL server configuration is left entirely to the user.
-- All six flat archives and their SHA256s were checked against the official
-- v26.2.0 checksums.txt. Installation never starts a server or creates an
-- identity database, authentication configuration, shell integration or service.

package = {
    spec = "2",
    name = "kratos",
    description = "Ory Kratos identity and user management server and CLI (without SQLite)",
    homepage = "https://www.ory.sh/kratos/",
    repo = "https://github.com/ory/kratos",
    docs = "https://www.ory.sh/docs/kratos/",
    maintainers = {"Ory"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"security", "cli", "server"},
    keywords = {"ory", "kratos", "identity", "authentication"},
    programs = {"kratos"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/ory/kratos/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/ory/kratos/releases/download/${tag}/kratos_${version}-linux_64bit.tar.gz",
                            aarch64 = "https://github.com/ory/kratos/releases/download/${tag}/kratos_${version}-linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/ory/kratos/releases/download/${tag}/kratos_${version}-macOS_64bit.tar.gz",
                            aarch64 = "https://github.com/ory/kratos/releases/download/${tag}/kratos_${version}-macOS_arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/ory/kratos/releases/download/${tag}/kratos_${version}-windows_64bit.zip",
                            aarch64 = "https://github.com/ory/kratos/releases/download/${tag}/kratos_${version}-windows_arm64.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/ory/kratos/releases/download/v${version}/kratos_${version}-linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "26.2.0" },
            ["26.2.0"] = {
                arch_alias = { x86_64 = "64bit", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "a20d2d8614202700dc479e464ae7a264bad871728f9eae939f81fc0c3e7b1b28",
                    aarch64 = "ca40d5d26e3c261d4a69036bcbbf2c6c4882334b267b21090b7f3929d96898dd",
                },
            },
        },
        macosx = {
            source = "https://github.com/ory/kratos/releases/download/v${version}/kratos_${version}-macOS_${arch_alias}.tar.gz",
            ["latest"] = { ref = "26.2.0" },
            ["26.2.0"] = {
                arch_alias = { x86_64 = "64bit", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "2b5916fc1b10817fe51befd94e91b576bf32e4e8b775751d2597801f1f649445",
                    aarch64 = "befa1ca96b75bfbcda4529715b4e609adaebe3a3a427fae9bb90aa32f353325e",
                },
            },
        },
        windows = {
            source = "https://github.com/ory/kratos/releases/download/v${version}/kratos_${version}-windows_${arch_alias}.zip",
            ["latest"] = { ref = "26.2.0" },
            ["26.2.0"] = {
                arch_alias = { x86_64 = "64bit", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "ae29571d2c9a400bd9c6df6c122c7a44b7d6e789deb05c7a1bc0785963cd201b",
                    aarch64 = "6c116a6c0edcaee094b707e4fa45aa1eb71a6290feff06995382fda97ce81e57",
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
    return payload.present({ "kratos", "LICENSE" })
        or payload.present({ "kratos.exe", "LICENSE" })
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then error("kratos: install_file is empty") end
    local normalized = archive:gsub("\\", "/")
    local parent = normalized:match("^(.*)/[^/]+$") or "."
    local is_win = normalized:match("%.zip$") ~= nil
    local exe = is_win and "kratos.exe" or "kratos"
    local dir = pkginfo.install_dir()

    os.tryrm(dir)
    fs.mkdir_p(dir)
    -- Archives are flat: extract only this archive, never the shared cache.
    if os.isfile(archive) then
        if is_win then
            payload.unpack{}
        else
            system.exec(string.format('tar -xzf "%s" -C "%s"', normalized, dir))
        end
    else
        -- Some client versions leave extracted files in place of the archive.
        for _, file in ipairs({ exe, "LICENSE", "README.md", "CHANGELOG.md" }) do
            if os.isfile(parent .. "/" .. file) then
                os.mv(parent .. "/" .. file, dir .. "/" .. file)
            end
        end
    end
    payload.require({ exe, "LICENSE" })
    if not is_win then
        system.exec(string.format('chmod +x "%s"', dir .. "/" .. exe))
    end
    return true
end

function config()
    xvm.add("kratos", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("kratos")
    return true
end
