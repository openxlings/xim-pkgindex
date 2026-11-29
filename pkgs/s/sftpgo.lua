-- Official portable bundles, verified against the v2.7.6 release API digests.
-- Keep all bundled templates, static assets, OpenAPI schemas and examples.
-- Linux binaries use the host glibc (x86_64 requires GLIBC_2.14 or newer).
-- No service, system user, listener, SSH or firewall configuration is created.
package = {
    spec = "2",
    name = "sftpgo",
    description = "Configurable SFTP, HTTP, FTP and WebDAV file transfer server",
    homepage = "https://sftpgo.com",
    authors = {"Nicola Murino", "SFTPGo contributors"},
    maintainers = {"https://github.com/drakkan/sftpgo/graphs/contributors"},
    licenses = {"AGPL-3.0-only"},
    repo = "https://github.com/drakkan/sftpgo",
    docs = "https://docs.sftpgo.com/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "server", "tools"},
    keywords = {"sftpgo", "sftp", "ftp", "webdav", "file-transfer"},
    programs = {"sftpgo"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/drakkan/sftpgo/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/drakkan/sftpgo/releases/download/${tag}/sftpgo_${tag}_linux_x86_64.tar.xz",
                            aarch64 = "https://github.com/drakkan/sftpgo/releases/download/${tag}/sftpgo_${tag}_linux_arm64.tar.xz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/drakkan/sftpgo/releases/download/${tag}/sftpgo_${tag}_macOS_x86_64.tar.xz",
                            aarch64 = "https://github.com/drakkan/sftpgo/releases/download/${tag}/sftpgo_${tag}_macOS_arm64.tar.xz",
                        },
                        windows = {
                            x86_64 = "https://github.com/drakkan/sftpgo/releases/download/${tag}/sftpgo_${tag}_windows_portable.zip",
                            aarch64 = "https://github.com/drakkan/sftpgo/releases/download/${tag}/sftpgo_${tag}_windows_portable.zip",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/drakkan/sftpgo/releases/download/v${version}/sftpgo_v${version}_linux_${arch_alias}.tar.xz",
            ["latest"] = { ref = "2.7.6" },
            ["2.7.6"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "71f5c9ae3284fc20bb606b2cf396db49645f9bdf4dba770cd76d6fd4720d5cb4",
                    aarch64 = "0d5c54a266515ae86a6a534e76c94807453353a1913ba3a26e81b9c20e548937",
                },
            },
        },
        macosx = {
            source = "https://github.com/drakkan/sftpgo/releases/download/v${version}/sftpgo_v${version}_macOS_${arch_alias}.tar.xz",
            ["latest"] = { ref = "2.7.6" },
            ["2.7.6"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "2e1b94db5d6ac82e0585c039d40f5a95e7b5421d9b454293cd3667ce575011cb",
                    aarch64 = "a6417b61789ec5dfb74269a3c9cb94c1c4ce9f2b95831467221e9c75c6fa82f7",
                },
            },
        },
        windows = {
            source = "https://github.com/drakkan/sftpgo/releases/download/v${version}/sftpgo_v${version}_windows_portable.zip",
            ["latest"] = { ref = "2.7.6" },
            ["2.7.6"] = {
                sha256 = {
                    x86_64 = "af3994bb690962c7575858aee368a4c1d6fd4748b35770bb0773eb06408d504d",
                    aarch64 = "af3994bb690962c7575858aee368a4c1d6fd4748b35770bb0773eb06408d504d",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local DATA_FILES = {
    "sftpgo.json",
    "templates/common/base.html",
    "templates/webadmin/base.html",
    "templates/webclient/base.html",
    "templates/email/reset-password.html",
    "templates/email/password-expiration.html",
    "static/favicon.png",
    "static/assets/css/style.bundle.css",
    "static/assets/js/scripts.bundle.js",
    "static/locales/en/translation.json",
    "openapi/openapi.yaml",
    "openapi/httpfs.yaml",
    "openapi/swagger-ui/index.html",
}

local function required_files(windows)
    local files = {
        windows and "sftpgo.exe" or "sftpgo",
        windows and "sftpgo.db" or "sqlite/sftpgo.db",
    }
    for _, file in ipairs(DATA_FILES) do files[#files + 1] = file end
    return files
end

function installed()
    return payload.present(required_files(false)) or payload.present(required_files(true))
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local parent = archive:match("^(.*)/[^/]+$") or "."
    local windows = archive:match("%.zip$") ~= nil
    local dir = pkginfo.install_dir()
    local exe = windows and "sftpgo.exe" or "sftpgo"
    if os.isfile(parent .. "/" .. exe) then
        -- These archives have no enclosing directory. Move their complete
        -- layout, not just the executable; init/ remains inert package data.
        local entries = windows and {
            "sftpgo.exe", "sftpgo.db", "sftpgo.json", "LICENSE.txt", "NOTICE.txt",
            "arm64", "x86", "openapi", "static", "templates",
        } or {
            "sftpgo", "sftpgo.json", "LICENSE", "NOTICE", "README.txt",
            "bash_completion", "zsh_completion", "init", "man", "openapi", "sqlite", "static", "templates",
        }
        os.tryrm(dir)
        fs.mkdir_p(dir)
        for _, entry in ipairs(entries) do os.mv(parent .. "/" .. entry, dir .. "/" .. entry) end
    elseif windows then
        payload.unpack{}
    else
        error("sftpgo: extracted portable bundle not found in " .. parent)
    end
    if windows then
        -- The portable ZIP contains x86_64 at its root and ARM64 in arm64/.
        -- This Windows process variable describes the process ABI, not the
        -- machine's emulation capabilities. os.arch() is not bound in hooks.
        local arch = (os.getenv("PROCESSOR_ARCHITECTURE") or ""):lower()
        if arch == "arm64" then
            payload.require({ "arm64/sftpgo.exe" })
            os.cp(dir .. "/arm64/sftpgo.exe", dir .. "/sftpgo.exe")
        elseif arch ~= "amd64" then
            error("sftpgo: cannot select a portable Windows binary for " .. tostring(arch))
        end
    end
    return payload.require(required_files(windows))
end

function config()
    local dir = pkginfo.install_dir()
    -- Only this program's shim receives immutable asset paths. Config, keys,
    -- logs and databases retain upstream user-selected/current-directory paths.
    xvm.add("sftpgo", {
        bindir = dir,
        envs = {
            SFTPGO_HTTPD__TEMPLATES_PATH = dir .. "/templates",
            SFTPGO_HTTPD__STATIC_FILES_PATH = dir .. "/static",
            SFTPGO_HTTPD__OPENAPI_PATH = dir .. "/openapi",
            SFTPGO_SMTP__TEMPLATES_PATH = dir .. "/templates",
        },
    })
    return true
end

function uninstall()
    xvm.remove("sftpgo")
    return true
end
