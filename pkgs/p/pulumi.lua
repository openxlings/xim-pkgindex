-- Pulumi's standalone CLI release archives are published by the upstream
-- GitHub project. The official pulumi-<version>-checksums.txt file provides
-- the SHA256 values below. Only the pulumi command is registered; language
-- runtimes and SDKs remain separate user choices.
-- Manual updates: the release updater is unavailable in the authoring
-- environment; re-verify every upstream CLI asset and checksum when bumping.
package = {
    spec = "2",
    name = "pulumi",
    description = "Infrastructure as code CLI for building, deploying, and managing cloud infrastructure",
    homepage = "https://www.pulumi.com/",
    authors = {"Pulumi"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/pulumi/pulumi",
    docs = "https://www.pulumi.com/docs/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "cloud", "devtools"},
    keywords = {"pulumi", "infrastructure", "iac", "cloud"},
    programs = {"pulumi"},
    xvm_enable = true,

    ci = { mirror = true },

    xpm = {
        linux = {
            source = "https://github.com/pulumi/pulumi/releases/download/v${version}/pulumi-v${version}-linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "3.278.0" },
            ["3.278.0"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "bc1b25c6ae82793ba1f0b890b2a6c0d380652694e42e8a2556736071eda9f583",
                    aarch64 = "35de8596e629caf1556ac7560cdbd5b09a07a096dda0e0dd035d09bb5a3287cb",
                },
            },
        },
        macosx = {
            source = "https://github.com/pulumi/pulumi/releases/download/v${version}/pulumi-v${version}-darwin-${arch_alias}.tar.gz",
            ["latest"] = { ref = "3.278.0" },
            ["3.278.0"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "2130033223f138d79a4d3ea6d7d9c33b2500e77b59b2e153f2aaa49b0908f446",
                    aarch64 = "cf1c6c0089364a6516ca8a49dc0c3f6b4337f0e634309a2864396e3c6036c591",
                },
            },
        },
        windows = {
            source = "https://github.com/pulumi/pulumi/releases/download/v${version}/pulumi-v${version}-windows-${arch_alias}.zip",
            ["latest"] = { ref = "3.278.0" },
            ["3.278.0"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e8fab3d2f8d1501524d0ef8fcfc7aaa5ea9e5ef35d4ecf6f7b17a43980ed8bb5",
                    aarch64 = "6656e114bbea7584d1740dde279920bca39654389fdea498df7733a999cc6262",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    local ext = tostring(pkginfo.install_file()):match("%.zip$") and ".exe" or ""
    return { "pulumi" .. ext }
end

function installed()
    return payload.present(required_files())
end

function install()
    payload.unpack{ extracted = { "pulumi" }, strip = 1 }
    payload.require(required_files())
    return true
end

function config()
    xvm.add("pulumi", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("pulumi")
    return true
end
