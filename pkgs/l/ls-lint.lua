-- Official v2.3.2 archives contain LICENSE and a platform-named executable.
-- Verified against checksums.txt, GitHub asset digests, and downloaded bytes.
-- Linux is statically linked; Windows imports only kernel32.dll.
package = {
    spec = "2",
    name = "ls-lint",
    description = "Fast directory and filename linter",
    homepage = "https://ls-lint.org",
    repo = "https://github.com/loeffel-io/ls-lint",
    docs = "https://ls-lint.org",
    maintainers = {"loeffel-io"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools"},
    keywords = {"lint", "filenames", "directories", "filesystem"},
    programs = {"ls-lint"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/loeffel-io/ls-lint/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/loeffel-io/ls-lint/releases/download/${tag}/ls-lint-linux-amd64.tar.gz",
                            aarch64 = "https://github.com/loeffel-io/ls-lint/releases/download/${tag}/ls-lint-linux-arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/loeffel-io/ls-lint/releases/download/${tag}/ls-lint-darwin-amd64.tar.gz",
                            aarch64 = "https://github.com/loeffel-io/ls-lint/releases/download/${tag}/ls-lint-darwin-arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/loeffel-io/ls-lint/releases/download/${tag}/ls-lint-windows-amd64.tar.gz",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/loeffel-io/ls-lint/releases/download/v${version}/ls-lint-linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.3.2" },
            ["2.3.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "35f2cfd41fd2aa25f388926554fde146395dee6e5030ead2de948181a1a27cef",
                    aarch64 = "e03e0fb960be3bf8119dacd5999468cb07a499b61db47e048a4feba7c526df5c",
                },
            },
        },
        macosx = {
            source = "https://github.com/loeffel-io/ls-lint/releases/download/v${version}/ls-lint-darwin-${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.3.2" },
            ["2.3.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "11193e99cec56efb1c351b9c52a588db5d4bb0cb54d866736fb9f6d8256e2eea",
                    aarch64 = "64a0b9a0b6da8d0149449a6dce899b67adb58f09a31904591633b2da9023cb1a",
                },
            },
        },
        windows = {
            -- Upstream publishes no Windows ARM64 asset.
            source = "https://github.com/loeffel-io/ls-lint/releases/download/v${version}/ls-lint-windows-${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.3.2" },
            ["2.3.2"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "cf47265d3abaefcc351b4692bdcb52b5ad911083ea384da1de59e1070206af0c",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files(exe)
    return {exe, "LICENSE"}
end

function installed()
    return payload.present(required_files("ls-lint"))
        or payload.present(required_files("ls-lint.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local parent, filename = archive:match("^(.*)/([^/]+)$")
    local source = assert(filename:match("^(ls%-lint%-.+)%.tar%.gz$"), "ls-lint: unexpected archive name")
    local suffix = source:match("windows") and ".exe" or ""
    local exe = "ls-lint" .. suffix
    local dir = pkginfo.install_dir()
    fs.mkdir_p(dir)
    os.mv(parent .. "/" .. source .. suffix, dir .. "/" .. exe)
    os.mv(parent .. "/LICENSE", dir .. "/LICENSE")
    payload.require(required_files(exe))
    return true
end

function config()
    xvm.add("ls-lint", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("ls-lint")
    return true
end
