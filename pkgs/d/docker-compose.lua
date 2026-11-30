package = {
    spec = "2",
    name = "docker-compose",
    description = "Standalone Docker Compose CLI; container operations require a Docker engine",
    homepage = "https://docs.docker.com/compose/",
    repo = "https://github.com/docker/compose",
    docs = "https://docs.docker.com/reference/cli/docker/compose/",
    maintainers = {"Docker"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "containers"},
    keywords = {"docker", "compose", "containers", "cli"},
    programs = {"docker-compose"},
    xvm_enable = true,

    -- Official standalone binaries; checksums are from the release's checksums.txt.
    -- This does not install a Docker daemon or modify Docker CLI plugin directories.
    xpm = {
        linux = {
            source = "https://github.com/docker/compose/releases/download/v${version}/docker-compose-linux-${arch}",
            ["latest"] = { ref = "5.8.1" },
            ["5.8.1"] = {
                sha256 = {
                    x86_64 = "cf2713394ca63900da5d00e0be12045634cea93a504e1ab2f2ae24eed7f2d359",
                    aarch64 = "e169103deb35aa6633a78eca0a2a0658275d573dd689a33c839c71badfa00cce",
                },
            },
        },
        macosx = {
            source = "https://github.com/docker/compose/releases/download/v${version}/docker-compose-darwin-${arch}",
            ["latest"] = { ref = "5.8.1" },
            ["5.8.1"] = {
                sha256 = {
                    x86_64 = "59ddcb7f6a077b2b11b361fca4c62a1de20fd44054ec6c98188c9bb993db4fbb",
                    aarch64 = "775ddf9cfad37b21a29dd83707481d3806c2a83ed2139bc5f19543857d341d81",
                },
            },
        },
        windows = {
            source = "https://github.com/docker/compose/releases/download/v${version}/docker-compose-windows-${arch}.exe",
            ["latest"] = { ref = "5.8.1" },
            ["5.8.1"] = {
                sha256 = {
                    x86_64 = "7a0e8c884521adfb5dbf7c6250f89172cd7f5cb68ce284c401cc3fe1a116f988",
                    aarch64 = "b20430bda14878cee26410c1aadd6e0282a44c26f81bad540d7c8c101b4b9139",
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

local function executable()
    return os.getenv("OS") == "Windows_NT" and "docker-compose.exe" or "docker-compose"
end

function installed()
    return payload.present({executable()})
end

function install()
    local src = pkginfo.install_file()
    local dir = pkginfo.install_dir()
    local exe = executable()
    local target = dir .. "/" .. exe
    if not os.isfile(src) then
        error("docker-compose: downloaded binary not found at " .. tostring(src))
    end
    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(src, target)
    if exe == "docker-compose" then
        system.exec(string.format('chmod +x "%s"', target))
    end
    return payload.require({exe})
end

function config()
    xvm.add("docker-compose", {bindir = pkginfo.install_dir()})
    return true
end

function uninstall()
    xvm.remove("docker-compose")
    return true
end
