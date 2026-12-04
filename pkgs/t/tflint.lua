-- Official v0.66.0 zips contain only tflint[.exe] at archive root.
-- All five downloads match upstream checksums.txt and GitHub asset digests.
-- Linux binaries are static Go ELF executables; no Terraform runtime is needed.
-- The bundled Terraform language rules work offline; third-party plugins are opt-in.
package = {
    spec = "2",
    name = "tflint",
    description = "Pluggable Terraform linter with bundled Terraform language rules",
    homepage = "https://github.com/terraform-linters/tflint",
    repo = "https://github.com/terraform-linters/tflint",
    docs = "https://github.com/terraform-linters/tflint/tree/master/docs",
    authors = {"terraform-linters"},
    maintainers = {"https://github.com/terraform-linters/tflint/graphs/contributors"},
    licenses = {"MPL-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"devops", "tools"},
    keywords = {"terraform", "linter", "iac", "tflint"},
    programs = {"tflint"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/terraform-linters/tflint/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/terraform-linters/tflint/releases/download/${tag}/tflint_linux_amd64.zip",
                        aarch64 = "https://github.com/terraform-linters/tflint/releases/download/${tag}/tflint_linux_arm64.zip",
                    },
                    macosx = {
                        x86_64 = "https://github.com/terraform-linters/tflint/releases/download/${tag}/tflint_darwin_amd64.zip",
                        aarch64 = "https://github.com/terraform-linters/tflint/releases/download/${tag}/tflint_darwin_arm64.zip",
                    },
                    windows = {
                        x86_64 = "https://github.com/terraform-linters/tflint/releases/download/${tag}/tflint_windows_amd64.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/terraform-linters/tflint/releases/download/v${version}/tflint_linux_${arch_alias}.zip",
            ["latest"] = { ref = "0.66.0" },
            ["0.66.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "22be11cadc25cd02401e94c0ccc91aa63467debb8485c2a755d98f4c0a9d1e2e",
                    aarch64 = "1105a0a5ddee7cdac7957a3475571a946b839192ea1bc0c722c6c4686001067e",
                },
            },
        },
        macosx = {
            source = "https://github.com/terraform-linters/tflint/releases/download/v${version}/tflint_darwin_${arch_alias}.zip",
            ["latest"] = { ref = "0.66.0" },
            ["0.66.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e2d98b60adb2602a252ee9efb036e237edf13c8fda91f4d513d3357e1a01a889",
                    aarch64 = "859b26af07ead7e65cee7eec9d050b2e2571dc28395b7a39191cae088cd67803",
                },
            },
        },
        windows = {
            -- Upstream does not publish a Windows ARM64 asset.
            source = "https://github.com/terraform-linters/tflint/releases/download/v${version}/tflint_windows_${arch_alias}.zip",
            ["latest"] = { ref = "0.66.0" },
            ["0.66.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "e3acd1d89c735ce6e09108c9277f26076ebeb385c1f77a73c1cbf1826ed626a7",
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

local function required_files()
    return { os.getenv("OS") == "Windows_NT" and "tflint.exe" or "tflint" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local files = required_files()
    if files[1] == "tflint.exe" then
        payload.unpack{}
    else
        -- xlings pre-extracts the flat POSIX zip beside its downloaded archive.
        local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
        local parent = assert(archive:match("^(.*)/[^/]+$"), "tflint: missing archive directory")
        local dir = pkginfo.install_dir()
        os.tryrm(dir)
        fs.mkdir_p(dir)
        os.mv(parent .. "/tflint", dir .. "/tflint")
        system.exec(string.format('chmod +x "%s/tflint"', dir))
    end
    return payload.require(files)
end

function config()
    xvm.add("tflint", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("tflint")
    return true
end
