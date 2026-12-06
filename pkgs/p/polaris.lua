package = {
    spec = "2",
    name = "polaris",
    description = "Audit Kubernetes manifests and clusters for best practices",
    homepage = "https://polaris.docs.fairwinds.com/",
    repo = "https://github.com/FairwindsOps/polaris",
    docs = "https://polaris.docs.fairwinds.com/",
    authors = { "Fairwinds" },
    licenses = { "Apache-2.0" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools" },
    keywords = { "kubernetes", "security", "audit", "manifests" },
    programs = { "polaris" },
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/FairwindsOps/polaris/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/FairwindsOps/polaris/releases/download/${tag}/polaris_${version}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/FairwindsOps/polaris/releases/download/${tag}/polaris_${version}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/FairwindsOps/polaris/releases/download/${tag}/polaris_${version}_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/FairwindsOps/polaris/releases/download/${tag}/polaris_${version}_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/FairwindsOps/polaris/releases/download/${tag}/polaris_${version}_windows_amd64.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/FairwindsOps/polaris/releases/download/v${version}/polaris_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "10.2.7" },
            ["10.2.7"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "ff861fcadb56563dbe7524835384bb4c5813c913ffa3fbe081e4fd1b6037fe81",
                    aarch64 = "8ea41fc82399d19e784155cec5962d2924ba0b2aee3f929d9a515548b916571e",
                },
            },
        },
        macosx = {
            source = "https://github.com/FairwindsOps/polaris/releases/download/v${version}/polaris_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "10.2.7" },
            ["10.2.7"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "8c09080c13f376fe193f1174cd078c22b00dc66385601b394b817f445a6f99cb",
                    aarch64 = "f528fc33ee94e40382837f983c218a985ba94955ca0453fc72c38ffc0c9cb445",
                },
            },
        },
        windows = {
            source = "https://github.com/FairwindsOps/polaris/releases/download/v${version}/polaris_${version}_windows_${arch_alias}.tar.gz",
            ["latest"] = { ref = "10.2.7" },
            ["10.2.7"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = { x86_64 = "61b05d1c5c3be48f9e73fda52f7beaddb4d23f9f9aa11e877d6ffd281d95700c" },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    return {
        os.getenv("OS") == "Windows_NT" and "polaris.exe" or "polaris",
        "LICENSE", "README.md",
    }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local parent = assert(archive:match("^(.*)/[^/]+$"), "polaris: missing archive directory")
    local dir = pkginfo.install_dir()
    -- The upstream tarballs are flat; xlings extracts their entries beside them.
    os.tryrm(dir)
    fs.mkdir_p(dir)
    for _, file in ipairs(required_files()) do
        local source = parent .. "/" .. file
        assert(os.isfile(source), "polaris: missing extracted file: " .. source)
        os.mv(source, dir .. "/" .. file)
    end
    return payload.require(required_files())
end

function config()
    xvm.add("polaris", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("polaris")
    return true
end
