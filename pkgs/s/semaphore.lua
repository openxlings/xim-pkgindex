-- Package only the MIT community build, not the enterprise-enabled semaphore_* assets.
-- Verified v2.20.23: all six downloaded archives match the community checksum
-- manifest and GitHub release API SHA256 digests. Each is flat: LICENSE and
-- semaphore[.exe]. The native Linux x86_64 binary is statically linked.
-- Installation never runs setup, starts a server, installs services or writes
-- host configuration. Supply your own config/database when starting the server.
-- Ansible, Terraform/OpenTofu, Git and other task executors are separate tools;
-- this portable standalone server does not install or configure them.
package = {
    spec = "2",
    name = "semaphore",
    description = "Semaphore UI community automation server (task executors installed separately)",
    homepage = "https://semaphoreui.com",
    authors = {"Semaphore UI contributors"},
    licenses = {"MIT"},
    repo = "https://github.com/semaphoreui/semaphore",
    docs = "https://docs.semaphoreui.com/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "automation", "server"},
    keywords = {"semaphore", "ansible", "terraform", "community", "automation"},
    programs = {"semaphore"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/semaphoreui/semaphore/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/semaphoreui/semaphore/releases/download/${tag}/semaphore_community_${version}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/semaphoreui/semaphore/releases/download/${tag}/semaphore_community_${version}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/semaphoreui/semaphore/releases/download/${tag}/semaphore_community_${version}_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/semaphoreui/semaphore/releases/download/${tag}/semaphore_community_${version}_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/semaphoreui/semaphore/releases/download/${tag}/semaphore_community_${version}_windows_amd64.zip",
                        aarch64 = "https://github.com/semaphoreui/semaphore/releases/download/${tag}/semaphore_community_${version}_windows_arm64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/semaphoreui/semaphore/releases/download/v${version}/semaphore_community_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.20.23" },
            ["2.20.23"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "11c74e0a7508900603dd624204d48c5e30907874688c4a624cd949ea4d4f7d59",
                    aarch64 = "ffe7c180527a065f6f2803597f4946ca1468463aa2e590bee8dc42349312f258",
                },
            },
        },
        macosx = {
            source = "https://github.com/semaphoreui/semaphore/releases/download/v${version}/semaphore_community_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.20.23" },
            ["2.20.23"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "97ce2ab20f0cc0e3ad6b91cd66e66d1876270bf1ce33e0f75c3b38ede41a0b93",
                    aarch64 = "6541d075405d70b0863110e232a754bf65e0f8e061824b3934d9963ebae8f228",
                },
            },
        },
        windows = {
            source = "https://github.com/semaphoreui/semaphore/releases/download/v${version}/semaphore_community_${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "2.20.23" },
            ["2.20.23"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "c151183a4ed702fa337ccb3d654aff48703cd5fa0d596d216e5a0d81c01f61fc",
                    aarch64 = "1c65b2af4b76d7a99b3eb36553d961b1f55cacbc84126d0dad443d45c579d638",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    local exe = os.getenv("OS") == "Windows_NT" and "semaphore.exe" or "semaphore"
    return {exe, "LICENSE"}
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    if archive:match("%.zip$") then
        payload.unpack({})
    else
        -- xlings extracts these flat tarballs beside install_file(), without a root directory.
        local parent = assert(archive:match("^(.*)/[^/]+$"), "semaphore: missing archive directory")
        local files = required_files()
        for _, file in ipairs(files) do
            assert(os.isfile(parent .. "/" .. file), "semaphore: missing " .. file)
        end
        local dir = pkginfo.install_dir()
        os.tryrm(dir)
        fs.mkdir_p(dir)
        for _, file in ipairs(files) do
            os.mv(parent .. "/" .. file, dir .. "/" .. file)
        end
    end
    return payload.require(required_files())
end

function config()
    xvm.add("semaphore", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("semaphore")
    return true
end
