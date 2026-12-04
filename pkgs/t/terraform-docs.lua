-- Official v0.25.1 archives are flat: terraform-docs[.exe], LICENSE, README.md.
-- All six archives were checked against the upstream .sha256sum and GitHub
-- asset digests. Linux binaries are static; macOS/Windows ship native binaries.
package = {
    spec = "2",
    name = "terraform-docs",
    description = "Generate documentation from Terraform modules in multiple formats",
    homepage = "https://terraform-docs.io/",
    repo = "https://github.com/terraform-docs/terraform-docs",
    docs = "https://terraform-docs.io/user-guide/introduction/",
    authors = {"terraform-docs contributors"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"development", "documentation", "tools"},
    keywords = {"terraform", "hcl", "documentation", "markdown", "json"},
    programs = {"terraform-docs"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/terraform-docs/terraform-docs/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/terraform-docs/terraform-docs/releases/download/${tag}/terraform-docs-${tag}-linux-amd64.tar.gz",
                            aarch64 = "https://github.com/terraform-docs/terraform-docs/releases/download/${tag}/terraform-docs-${tag}-linux-arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/terraform-docs/terraform-docs/releases/download/${tag}/terraform-docs-${tag}-darwin-amd64.tar.gz",
                            aarch64 = "https://github.com/terraform-docs/terraform-docs/releases/download/${tag}/terraform-docs-${tag}-darwin-arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/terraform-docs/terraform-docs/releases/download/${tag}/terraform-docs-${tag}-windows-amd64.zip",
                            aarch64 = "https://github.com/terraform-docs/terraform-docs/releases/download/${tag}/terraform-docs-${tag}-windows-arm64.zip",
                        },
                    },
                    required = true,
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/terraform-docs/terraform-docs/releases/download/v${version}/terraform-docs-v${version}-linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.25.1" },
            ["0.25.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "246f1a3211c9dbbed4c4af82b856dbd40acda78816ac8cdb5203c2869b659c76",
                    aarch64 = "a5b4b1ae887138fe1c617fe4e1aea272511d9a7ffc2cf98b0a2aacd87b348b56",
                },
            },
        },
        macosx = {
            source = "https://github.com/terraform-docs/terraform-docs/releases/download/v${version}/terraform-docs-v${version}-darwin-${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.25.1" },
            ["0.25.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "a6d20108903921988075dabd5ce85602ccd551a4c8d8c83070289d928829e04e",
                    aarch64 = "b2d2c6a618f331cacb2f766102a8e917fec758bca9573e3e539a799ae4bce225",
                },
            },
        },
        windows = {
            source = "https://github.com/terraform-docs/terraform-docs/releases/download/v${version}/terraform-docs-v${version}-windows-${arch_alias}.zip",
            ["latest"] = { ref = "0.25.1" },
            ["0.25.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "b9d1ceaf9136fcf4ddce55a5590cc4fca19ac349542c51c28b8dfa642ed85fa8",
                    aarch64 = "1a47cf415b13e909b124803a7a6de8662a821b0c895dcf82f8faceab654043b7",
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
    local windows = os.getenv("OS") == "Windows_NT"
    return { windows and "terraform-docs.exe" or "terraform-docs", "LICENSE", "README.md" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    local files = required_files()
    if archive:match("%.zip$") then
        payload.unpack{}
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        if os.isfile(archive) then
            -- POSIX tarballs have no wrapper directory to move with unpack().
            shell.exec({"tar", "-xzf", archive, "-C", dir})
        else
            -- Older clients may discard an archive after flat extraction.
            local parent = archive:gsub("\\", "/"):match("^(.*)/[^/]+$") or "."
            for _, file in ipairs(files) do
                if not os.isfile(parent .. "/" .. file) then
                    error("terraform-docs: missing extracted file " .. parent .. "/" .. file)
                end
                os.mv(parent .. "/" .. file, dir .. "/" .. file)
            end
        end
        shell.exec({"chmod", "+x", dir .. "/terraform-docs"})
    end
    payload.require(files)
    return true
end

function config()
    xvm.add("terraform-docs", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("terraform-docs")
    return true
end
