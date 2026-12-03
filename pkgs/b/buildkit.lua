package = {
    spec = "2",

    name = "buildkit",
    description = "Concurrent, cache-efficient build toolkit (buildctl client and buildkitd daemon)",
    homepage = "https://github.com/moby/buildkit",
    maintainers = {"Moby Project"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/moby/buildkit",
    docs = "https://github.com/moby/buildkit#readme",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "containers", "tools"},
    keywords = {"buildkit", "buildctl", "container", "builder"},

    programs = {"buildctl", "buildkitd"},
    xvm_enable = true,

    -- Manually maintained: xpkgindex-update is unavailable in the authoring environment.
    xpm = {
        linux = {
            ["latest"] = { ref = "0.35.1" },
            ["0.35.1"] = {
                url = "https://github.com/moby/buildkit/releases/download/v${version}/buildkit-v${version}.linux-${arch_alias}.tar.gz",
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "b248c2b91698aafef11818fe8b681dc5e341581f7d5676709ff45ca1f29b0408",
                    aarch64 = "46c7d1799250bd8b31266ed718715ab9d3464bad0455d5bfbe48e2eeb92ca965",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")

-- xlings extracts this archive into the shared runtimedir/bin, so move only
-- the named upstream binaries instead of taking ownership of that directory.
local BINARIES = {
    "buildctl", "buildkitd", "buildkit-runc",
    "buildkit-cni-bridge", "buildkit-cni-firewall",
    "buildkit-cni-host-local", "buildkit-cni-loopback",
    "buildkit-qemu-aarch64", "buildkit-qemu-arm", "buildkit-qemu-i386",
    "buildkit-qemu-ppc64le", "buildkit-qemu-riscv64", "buildkit-qemu-s390x",
}

-- installed() answers the question install() ends on: every binary this
-- recipe moves is in place. A sample would let a half-landed archive report
-- "installed" while buildkitd's helper set is incomplete.
function installed()
    local dir = pkginfo.install_dir() .. "/bin"
    for _, binary in ipairs(BINARIES) do
        if not os.isfile(dir .. "/" .. binary) then return false end
    end
    return true
end

function install()
    local archive = pkginfo.install_file()
    local runtime_dir = archive:match("^(.*)/[^/]+$")
    local source = runtime_dir .. "/bin"
    local dir = pkginfo.install_dir()

    for _, binary in ipairs(BINARIES) do
        assert(os.isfile(source .. "/" .. binary), "buildkit: archive is missing " .. binary)
    end

    os.tryrm(dir)
    os.mkdir(dir)
    os.mkdir(dir .. "/bin")
    for _, binary in ipairs(BINARIES) do
        os.mv(source .. "/" .. binary, dir .. "/bin/" .. binary)
    end

    assert(os.isfile(dir .. "/bin/buildctl"), "buildkit: buildctl is missing after installation")
    assert(os.isfile(dir .. "/bin/buildkitd"), "buildkit: buildkitd is missing after installation")
    return true
end

function config()
    local bindir = pkginfo.install_dir() .. "/bin"
    xvm.add("buildkit", { type = "group" })
    xvm.add("buildctl", { bindir = bindir })
    xvm.add("buildkitd", { bindir = bindir })
    return true
end

function uninstall()
    xvm.remove("buildkit")
    xvm.remove("buildctl")
    xvm.remove("buildkitd")
    return true
end

