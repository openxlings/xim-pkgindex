-- Official v1.124.0 archives verified against process-compose_checksums.txt
-- and GitHub's release asset digests. Upstream's .goreleaser.yaml builds
-- Linux, macOS and Windows for both amd64 and arm64 with CGO_ENABLED=0.
package = {
    spec = "2",
    name = "process-compose",
    description = "Schedule and orchestrate non-containerized processes with YAML, a TUI and CLI",
    homepage = "https://f1bonacc1.github.io/process-compose/",
    repo = "https://github.com/F1bonacc1/process-compose",
    docs = "https://f1bonacc1.github.io/process-compose/launcher/",
    authors = {"F1bonacc1"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "cli"},
    keywords = {"process", "orchestration", "compose", "scheduler"},
    programs = {"process-compose"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/F1bonacc1/process-compose/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/F1bonacc1/process-compose/releases/download/${tag}/process-compose_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/F1bonacc1/process-compose/releases/download/${tag}/process-compose_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/F1bonacc1/process-compose/releases/download/${tag}/process-compose_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/F1bonacc1/process-compose/releases/download/${tag}/process-compose_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/F1bonacc1/process-compose/releases/download/${tag}/process-compose_windows_amd64.zip",
                        aarch64 = "https://github.com/F1bonacc1/process-compose/releases/download/${tag}/process-compose_windows_arm64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/F1bonacc1/process-compose/releases/download/v${version}/process-compose_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.124.0" },
            ["1.124.0"] = {
                arch_alias = {x86_64 = "amd64", aarch64 = "arm64"},
                sha256 = {
                    x86_64 = "487ce011d5324b4578d3ec1860aaa1dd3a95bd4b2b433e03791f73a23d215fd3",
                    aarch64 = "98e02400a05d1da74a6506a4ffb2682b1205b18f02ecfbfdea1005f9389fc52d",
                },
            },
        },
        macosx = {
            source = "https://github.com/F1bonacc1/process-compose/releases/download/v${version}/process-compose_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.124.0" },
            ["1.124.0"] = {
                arch_alias = {x86_64 = "amd64", aarch64 = "arm64"},
                sha256 = {
                    x86_64 = "45d5234095de27b23445041a56cce5e5f3a80d6b303fccbceba94db0cd13563d",
                    aarch64 = "818e29bdb75ec5c5e1fa9af64773964f513c8d0fe995c2e48328b4eaa1ea4789",
                },
            },
        },
        windows = {
            source = "https://github.com/F1bonacc1/process-compose/releases/download/v${version}/process-compose_windows_${arch_alias}.zip",
            ["latest"] = { ref = "1.124.0" },
            ["1.124.0"] = {
                arch_alias = {x86_64 = "amd64", aarch64 = "arm64"},
                sha256 = {
                    x86_64 = "a77d51dcb34e3e8d2b88af372ada7ca8a62cb87f0c6af0f78834c0fd6c95e2a7",
                    aarch64 = "e6aa71e4beec37d37834ca01b722cda0d71a198822f494014438672ac5fcae46",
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
    local windows = tostring(pkginfo.install_file()):match("%.zip$") ~= nil
    return {windows and "process-compose.exe" or "process-compose", "LICENSE", "README.md"}
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local dir = pkginfo.install_dir()
    local files = required_files()
    if archive:match("%.zip$") then
        -- Flat Windows zip; use the shared helper's native System32 tar,
        -- never Git for Windows' GNU tar (which cannot read zip archives).
        payload.unpack{}
    else
        -- The runtime pre-extracts the flat POSIX tarballs beside the archive.
        local parent = assert(archive:match("^(.*)/[^/]+$"), "process-compose: missing archive parent")
        os.tryrm(dir)
        fs.mkdir_p(dir)
        for _, file in ipairs(files) do
            local src = parent .. "/" .. file
            if not os.isfile(src) then error("process-compose: missing extracted file " .. src) end
            os.mv(src, dir .. "/" .. file)
        end
        shell.exec({"chmod", "+x", dir .. "/process-compose"})
    end
    payload.require(files)
    return true
end

function config()
    xvm.add("process-compose", {bindir = pkginfo.install_dir()})
    return true
end

function uninstall()
    xvm.remove("process-compose")
    return true
end
