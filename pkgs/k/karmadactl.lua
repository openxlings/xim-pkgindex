-- karmadactl is the standalone Karmada CLI; this package does not install kubectl-karmada,
-- cluster manifests, or controllers. The official v1.19.2 release has Linux and Darwin
-- archives for amd64/arm64 only; no Windows payload is published.
--
-- Archive SHA256 values below were checked against each official .sha256 sidecar and
-- re-downloaded archive; they also match GitHub's release-asset SHA256 digests.
package = {
    spec = "2",
    name = "karmadactl",
    description = "Karmada command-line tool for managing a Kubernetes Cluster Federation",
    homepage = "https://karmada.io",
    authors = {"Karmada Authors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/karmada-io/karmada",
    docs = "https://karmada.io/docs/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"devops", "kubernetes", "tools"},
    keywords = {"karmada", "karmadactl", "kubernetes", "multicluster"},
    programs = {"karmadactl"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/karmada-io/karmada/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/karmada-io/karmada/releases/download/${tag}/karmadactl-linux-amd64.tgz",
                        aarch64 = "https://github.com/karmada-io/karmada/releases/download/${tag}/karmadactl-linux-arm64.tgz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/karmada-io/karmada/releases/download/${tag}/karmadactl-darwin-amd64.tgz",
                        aarch64 = "https://github.com/karmada-io/karmada/releases/download/${tag}/karmadactl-darwin-arm64.tgz",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/karmada-io/karmada/releases/download/v${version}/karmadactl-linux-${arch_alias}.tgz",
            ["latest"] = { ref = "1.19.2" },
            ["1.19.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "9b7a030b408177cdb78937c12bc06a3c7a28f83ab67c26664c4714a806161f4a",
                    aarch64 = "8828f7581c7f335029bcb4a0959c9092c8f71c983510a1aedbcc88a5e6ff370f",
                },
            },
        },
        macosx = {
            source = "https://github.com/karmada-io/karmada/releases/download/v${version}/karmadactl-darwin-${arch_alias}.tgz",
            ["latest"] = { ref = "1.19.2" },
            ["1.19.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e843be5262bb4249afa0df02b519b638b8c7b010c652c16b27297519ae9caab8",
                    aarch64 = "a0f4016ac1fe28da864de61e2c6d0844fd8b09eea5879234561bc31f21ae7caa",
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

local REQUIRED_FILES = {"karmadactl", "LICENSE"}

function installed()
    return payload.present(REQUIRED_FILES)
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then
        error("karmadactl: install_file is empty")
    end

    local dir = pkginfo.install_dir()
    local normalized = archive:gsub("\\", "/")
    local parent = normalized:match("^(.*)/[^/]+$") or "."
    os.tryrm(dir)
    fs.mkdir_p(dir)

    if os.isfile(archive) then
        -- The upstream tarball is flat. Extract only this asset into the package root.
        system.exec(string.format([[tar -xzf "%s" -C "%s"]], normalized, dir))
    else
        -- Some clients leave tar contents extracted beside the archive already.
        for _, name in ipairs(REQUIRED_FILES) do
            local extracted = parent .. "/" .. name
            if not os.isfile(extracted) then
                error("karmadactl: archive and extracted file are both missing: " .. extracted)
            end
            os.mv(extracted, dir .. "/" .. name)
        end
    end

    system.exec(string.format([[chmod +x "%s/karmadactl"]], dir))
    payload.require(REQUIRED_FILES)
    return true
end

function config()
    xvm.add("karmadactl", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("karmadactl")
    return true
end
