-- HashiCorp Nomad CLI and workload orchestrator. Verified 2.1.1 release
-- archives are flat and contain the executable plus LICENSE.txt.
-- Nomad clients need elevated Linux privileges for workload isolation; this
-- package only installs the CLI and does not configure or start an agent.
package = {
    spec = "2",
    name = "nomad",
    description = "A flexible workload orchestrator for containers and non-containerized applications",
    homepage = "https://www.nomadproject.io/",
    authors = {"HashiCorp"},
    licenses = {"BSL-1.1"},
    repo = "https://github.com/hashicorp/nomad",
    docs = "https://developer.hashicorp.com/nomad/docs",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"orchestration", "devops", "cloud", "cli", "tools"},
    keywords = {"nomad", "hashicorp", "workload-orchestrator", "scheduler", "devops"},
    programs = {"nomad"},
    xvm_enable = true,

    xpm = {
        linux = {
            source = "https://releases.hashicorp.com/nomad/${version}/nomad_${version}_linux_${arch_alias}.zip",
            deps = {"xim:glibc@>=2.17"},
            ["latest"] = { ref = "2.1.1" },
            ["2.1.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "073084f7690fdaea756ff1eff8b669b25c3a6c17778f19ae0c47606973ed3f39",
                    aarch64 = "ed7222af2f9b924262a8c4e053688ad9e7a7c82fa9485d6d147261072b3b8d50",
                },
            },
        },
        macosx = {
            source = "https://releases.hashicorp.com/nomad/${version}/nomad_${version}_darwin_${arch_alias}.zip",
            ["latest"] = { ref = "2.1.1" },
            ["2.1.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "c63035fb9d8fa760189a664d7e25a1083d6f5dcf520060b454ace263f779ef0e",
                    aarch64 = "5aa9e30a8649608b790daad92177a40e7ca0109b03205a587ede9850811d1a77",
                },
            },
        },
        windows = {
            source = "https://releases.hashicorp.com/nomad/${version}/nomad_${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "2.1.1" },
            ["2.1.1"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "b15fabb13a86a270b6e673ef93dd47e368463d516b958fea86d571227b27d8f2",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local required_files = {"nomad", "LICENSE.txt"}
local windows_files = {"nomad.exe", "LICENSE.txt"}

function installed()
    return payload.present(required_files) or payload.present(windows_files)
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then
        error("nomad: install_file is empty")
    end

    local dir = pkginfo.install_dir()
    local normalized = archive:gsub("\\", "/")
    local parent = normalized:match("^(.*)/[^/]+$") or "."
    local is_windows = normalized:match("_windows_") ~= nil
    local exe = is_windows and "nomad.exe" or "nomad"
    local required = is_windows and windows_files or required_files

    os.tryrm(dir)
    if os.isfile(parent .. "/" .. exe) then
        fs.mkdir_p(dir)
        for _, file in ipairs({exe, "LICENSE.txt"}) do
            local source = parent .. "/" .. file
            if not os.isfile(source) then
                error("nomad: extracted archive is missing " .. source)
            end
            os.mv(source, dir .. "/" .. file)
        end
    elseif is_windows then
        payload.unpack{}
    else
        error("nomad: extracted executable not found beside " .. archive)
    end

    return payload.require(required)
end

function config()
    xvm.add("nomad", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("nomad")
    return true
end
