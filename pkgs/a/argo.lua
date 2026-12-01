-- Official CLI gzip payloads; hashes match argo-workflows-cli-checksums.txt
-- and GitHub release asset digests. Windows upstream provides amd64 only.
package = {
    spec = "2",
    name = "argo",
    description = "Argo Workflows CLI for orchestrating Kubernetes workflows",
    homepage = "https://argo-workflows.readthedocs.io",
    repo = "https://github.com/argoproj/argo-workflows",
    docs = "https://argo-workflows.readthedocs.io/en/latest/cli/argo/",
    authors = { "Argo Project" },
    licenses = { "Apache-2.0" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "devops" },
    keywords = { "argo", "workflows", "kubernetes" },
    programs = { "argo" },
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/argoproj/argo-workflows/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/argoproj/argo-workflows/releases/download/${tag}/argo-linux-amd64.gz",
                            aarch64 = "https://github.com/argoproj/argo-workflows/releases/download/${tag}/argo-linux-arm64.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/argoproj/argo-workflows/releases/download/${tag}/argo-darwin-amd64.gz",
                            aarch64 = "https://github.com/argoproj/argo-workflows/releases/download/${tag}/argo-darwin-arm64.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/argoproj/argo-workflows/releases/download/${tag}/argo-windows-amd64.exe.gz",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/argoproj/argo-workflows/releases/download/v${version}/argo-linux-${arch_alias}.gz",
            ["latest"] = { ref = "4.1.7" },
            ["4.1.7"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "bd1901b10c72c6e0d858cdab3f48a18f035aa90bbf5c13d9e64f08e4d9807fa4",
                    aarch64 = "048f6fa3d435fcf3e0bb488c512ccb16e5761394dd1bbbfca2ab6470759a7a59",
                },
            },
        },
        macosx = {
            source = "https://github.com/argoproj/argo-workflows/releases/download/v${version}/argo-darwin-${arch_alias}.gz",
            ["latest"] = { ref = "4.1.7" },
            ["4.1.7"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "41bf60bf99754971d56fdde152f46893e4e6689fe9be4f5868fa1919cd1c422a",
                    aarch64 = "fba06e0e8972e814802303d01b2f5bd729095dadc29983859633f563c7c7aa1d",
                },
            },
        },
        windows = {
            source = "https://github.com/argoproj/argo-workflows/releases/download/v${version}/argo-windows-amd64.exe.gz",
            ["latest"] = { ref = "4.1.7" },
            ["4.1.7"] = {
                sha256 = {
                    x86_64 = "a1efa78043848b232f43960efb0e24cb816696e08bd58b2989c0480e01bf9d59",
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
    return { os.getenv("OS") == "Windows_NT" and "argo.exe" or "argo" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file() or ""):gsub("\\", "/")
    local dir = pkginfo.install_dir()
    local files = required_files()
    local target = dir .. "/" .. files[1]
    local unpacked = archive:gsub("%.gz$", "")
    os.tryrm(dir)
    fs.mkdir_p(dir)
    if unpacked ~= archive and os.isfile(unpacked) then
        os.mv(unpacked, target)
    elseif archive:match("%.gz$") and os.isfile(archive) then
        -- A bare gzip is not a tar archive. Pick the destination explicitly,
        -- without depending on gzip FNAME or a particular client's extraction.
        if files[1] == "argo.exe" then
            local script = "$ErrorActionPreference='Stop'; $src=[IO.File]::OpenRead('"
                .. archive:gsub("'", "''") .. "'); try { $gz=New-Object IO.Compression.GZipStream($src,[IO.Compression.CompressionMode]::Decompress); try { $dst=[IO.File]::Create('"
                .. target:gsub("'", "''") .. "'); try { $gz.CopyTo($dst) } finally { $dst.Dispose() } } finally { $gz.Dispose() } } finally { $src.Dispose() }"
            shell.exec({ "powershell", "-NoProfile", "-NonInteractive", "-Command", script })
        else
            shell.exec({ "sh", "-c", 'gzip -dc "$1" > "$2"', "_", archive, target })
        end
    else
        error("argo: gzip payload missing: " .. archive)
    end
    if files[1] == "argo" then shell.exec({ "chmod", "+x", target }) end
    payload.require(files)
    return true
end

function config()
    xvm.add("argo", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("argo")
    return true
end
