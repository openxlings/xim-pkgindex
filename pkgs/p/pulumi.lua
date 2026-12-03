package = {
    spec = "2",
    name = "pulumi",
    description = "Infrastructure as code platform CLI",
    homepage = "https://www.pulumi.com/",
    authors = {"Pulumi contributors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/pulumi/pulumi",
    docs = "https://www.pulumi.com/docs/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"development", "cloud", "tools"},
    keywords = {"pulumi", "infrastructure", "iac", "cloud"},
    programs = {"pulumi"},
    xvm_enable = true,
    xpm = {
        linux = {
            ["latest"] = { ref = "3.278.0" },
            ["3.278.0"] = {
                x86_64 = {
                    url = "https://github.com/pulumi/pulumi/releases/download/v3.278.0/pulumi-v3.278.0-linux-x64.tar.gz",
                    sha256 = "bc1b25c6ae82793ba1f0b890b2a6c0d380652694e42e8a2556736071eda9f583",
                },
                aarch64 = {
                    url = "https://github.com/pulumi/pulumi/releases/download/v3.278.0/pulumi-v3.278.0-linux-arm64.tar.gz",
                    sha256 = "35de8596e629caf1556ac7560cdbd5b09a07a096dda0e0dd035d09bb5a3287cb",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "3.278.0" },
            ["3.278.0"] = {
                x86_64 = {
                    url = "https://github.com/pulumi/pulumi/releases/download/v3.278.0/pulumi-v3.278.0-darwin-x64.tar.gz",
                    sha256 = "2130033223f138d79a4d3ea6d7d9c33b2500e77b59b2e153f2aaa49b0908f446",
                },
                aarch64 = {
                    url = "https://github.com/pulumi/pulumi/releases/download/v3.278.0/pulumi-v3.278.0-darwin-arm64.tar.gz",
                    sha256 = "cf1c6c0089364a6516ca8a49dc0c3f6b4337f0e634309a2864396e3c6036c591",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "3.278.0" },
            ["3.278.0"] = {
                x86_64 = {
                    url = "https://github.com/pulumi/pulumi/releases/download/v3.278.0/pulumi-v3.278.0-windows-x64.zip",
                    sha256 = "e8fab3d2f8d1501524d0ef8fcfc7aaa5ea9e5ef35d4ecf6f7b17a43980ed8bb5",
                },
                aarch64 = {
                    url = "https://github.com/pulumi/pulumi/releases/download/v3.278.0/pulumi-v3.278.0-windows-arm64.zip",
                    sha256 = "6656e114bbea7584d1740dde279920bca39654389fdea498df7733a999cc6262",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

function installed()
    return payload.present({ "pulumi" }) or payload.present({ "pulumi.exe" })
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then error("pulumi: install_file is empty") end

    local is_windows = archive:match("%.zip$") ~= nil
    payload.unpack({
        extracted = is_windows and "pulumi/bin" or "pulumi",
        strip = is_windows and 2 or nil,
    })
    payload.require({ is_windows and "pulumi.exe" or "pulumi" })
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
