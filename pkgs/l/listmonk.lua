-- Official v6.2.0 flat archives: listmonk[.exe], LICENSE and README.md.
-- Linux is static Go; macOS/Windows require only operating-system libraries.
-- Manual updates: upstream /latest currently selects v7.0.0-beta.3; review
-- stable releases and all six artifacts before moving latest.
-- Command distribution only: no server startup, PostgreSQL provisioning,
-- database initialization/migrations, SMTP traffic or host configuration.
-- A production deployment needs a user-managed PostgreSQL database and SMTP.
-- The embedded upstream sample is generated only inside this package directory.
package = {
    spec = "2",
    name = "listmonk",
    description = "Self-hosted newsletter and mailing list manager (requires user-managed PostgreSQL)",
    homepage = "https://listmonk.app/",
    authors = {"Kailash Nadh", "listmonk contributors"},
    maintainers = {"knadh"},
    licenses = {"AGPL-3.0"},
    repo = "https://github.com/knadh/listmonk",
    docs = "https://listmonk.app/docs/installation/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "tools"},
    keywords = {"listmonk", "newsletter", "mailing-list", "email"},
    programs = {"listmonk"},
    xvm_enable = true,
    xpm = {
        linux = {
            source = "https://github.com/knadh/listmonk/releases/download/v${version}/listmonk_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "6.2.0" },
            ["6.2.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "ce78c89d8aac0df3ffe0e110b008e7bb5dae13e6ad0c57b43aa7094971e8698e",
                    aarch64 = "7e8f77dcdd2caf83b4b7774ecc44de7cea6852596084a4a2b5aab15464a45549",
                },
            },
        },
        macosx = {
            source = "https://github.com/knadh/listmonk/releases/download/v${version}/listmonk_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "6.2.0" },
            ["6.2.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e74d487d0a0b231b58eb9cccd55a62bf31047f3838ddfb8c4ca0872ec6a675d4",
                    aarch64 = "692ebcbec722319c1d0c7705ea0d7191e1be38e8ec40b417f2f9210fbe4c601b",
                },
            },
        },
        windows = {
            source = "https://github.com/knadh/listmonk/releases/download/v${version}/listmonk_${version}_windows_${arch_alias}.tar.gz",
            ["latest"] = { ref = "6.2.0" },
            ["6.2.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "4c05f28d267d4e9cfb85e1ab9ba32cde50954ac5715472721a5325cd0a39880e",
                    aarch64 = "ccc163bb93277d4e0d589596757ea79f9676b4208efe14c45e0b8a143ffb0a3a",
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
import("xim.pkgindex.shell")
import("xim.pkgindex.winpath")

local function is_windows()
    return os.getenv("OS") == "Windows_NT"
        or pkginfo.install_dir():match("^[A-Za-z]:") ~= nil
end

local function required_files()
    return { is_windows() and "listmonk.exe" or "listmonk", "LICENSE", "README.md", "config.toml.sample" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    local dir = pkginfo.install_dir()
    if archive == "" or not os.isfile(archive) then
        error("listmonk: archive not found: " .. archive)
    end
    os.tryrm(dir)
    fs.mkdir_p(dir)
    if is_windows() then
        local root = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
        -- exec-quoting-ok: use the native system tar, never an MSYS tar parsing drive letters as hosts.
        system.exec(root .. "\\System32\\tar.exe -xzf " .. shell.quote(winpath.native(archive))
            .. " -C " .. shell.quote(winpath.native(dir)))
    else
        shell.exec({"tar", "-xzf", archive, "-C", dir})
    end
    local exe = dir .. (is_windows() and "/listmonk.exe" or "/listmonk")
    payload.require({ is_windows() and "listmonk.exe" or "listmonk", "LICENSE", "README.md" })
    if is_windows() then exe = winpath.native(exe) end
    local sample = dir .. "/config.toml.sample"
    if is_windows() then sample = winpath.native(sample) end
    -- Upstream exits before loading configuration or connecting to PostgreSQL.
    shell.exec({exe, "--new-config", "--config", sample})
    payload.require(required_files())
    return true
end

function config()
    xvm.add("listmonk", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("listmonk")
    return true
end
