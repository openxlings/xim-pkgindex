-- Official Volta v2.0.2 portable release archives. Hashes computed from the
-- downloaded upstream GitHub release assets on 2026-12-03; macOS ships one
-- universal x86_64/aarch64 archive. The two Windows MSI assets are not used.
package = {
    spec = "2",
    name = "volta",
    description = "JavaScript toolchain manager with project-pinned Node.js and package managers",
    homepage = "https://volta.sh",
    docs = "https://docs.volta.sh/guide/",
    repo = "https://github.com/volta-cli/volta",
    authors = {"Volta contributors"},
    licenses = {"BSD-2-Clause"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"development", "tools"},
    keywords = {"javascript", "nodejs", "toolchain", "version-manager"},
    programs = {"volta"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/volta-cli/volta/releases",
            resources = {
                GLOBAL = { required = true, url = {
                    linux = {
                        x86_64 = "https://github.com/volta-cli/volta/releases/download/${tag}/volta-${version}-linux.tar.gz",
                        aarch64 = "https://github.com/volta-cli/volta/releases/download/${tag}/volta-${version}-linux-arm.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/volta-cli/volta/releases/download/${tag}/volta-${version}-macos.tar.gz",
                        aarch64 = "https://github.com/volta-cli/volta/releases/download/${tag}/volta-${version}-macos.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/volta-cli/volta/releases/download/${tag}/volta-${version}-windows.zip",
                        aarch64 = "https://github.com/volta-cli/volta/releases/download/${tag}/volta-${version}-windows-arm64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            ["latest"] = { ref = "2.0.2" },
            ["2.0.2"] = {
                x86_64 = {
                    url = "https://github.com/volta-cli/volta/releases/download/v2.0.2/volta-2.0.2-linux.tar.gz",
                    sha256 = "6cec054c911fb925b629a09455775af6e95dc0f5694a4c28b63979ab9ef18037",
                },
                aarch64 = {
                    url = "https://github.com/volta-cli/volta/releases/download/v2.0.2/volta-2.0.2-linux-arm.tar.gz",
                    sha256 = "1eb92f8b711753aa576352b2e580b2f3fdadeab8664929ca1da3d0de65448517",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "2.0.2" },
            ["2.0.2"] = {
                x86_64 = {
                    url = "https://github.com/volta-cli/volta/releases/download/v2.0.2/volta-2.0.2-macos.tar.gz",
                    sha256 = "57f7b51d6fb975f5c48b5ddf68f75103055e19fd822e3e2ce58d2be6ab78977d",
                },
                aarch64 = {
                    url = "https://github.com/volta-cli/volta/releases/download/v2.0.2/volta-2.0.2-macos.tar.gz",
                    sha256 = "57f7b51d6fb975f5c48b5ddf68f75103055e19fd822e3e2ce58d2be6ab78977d",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "2.0.2" },
            ["2.0.2"] = {
                x86_64 = {
                    url = "https://github.com/volta-cli/volta/releases/download/v2.0.2/volta-2.0.2-windows.zip",
                    sha256 = "d7678a485e2fc9b1a3f7e9da256d8b88a97d7e4c45e63701c4874f6c2a587e0f",
                },
                aarch64 = {
                    url = "https://github.com/volta-cli/volta/releases/download/v2.0.2/volta-2.0.2-windows-arm64.zip",
                    sha256 = "a996918b7a7bf2af9ceffce005208943f4eeaf779757ca73f5dfaa91a0072ad7",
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
import("xim.libxpkg.log")

local function required_files(ext)
    return {"volta" .. ext, "volta-shim" .. ext, "volta-migrate" .. ext}
end

function installed()
    return payload.present(required_files(""))
        or payload.present(required_files(".exe"))
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then
        error("volta: install_file is empty")
    end

    local normalized = archive:gsub("\\", "/")
    local dir = pkginfo.install_dir()
    local parent = normalized:match("^(.*)/[^/]+$") or "."
    local is_zip = normalized:match("%.zip$") ~= nil
    local ext = is_zip and ".exe" or ""
    local files = required_files(ext)
    os.tryrm(dir)

    if is_zip then
        if os.isfile(archive) then
            payload.unpack{}
        else
            -- xlings may already have expanded a flat archive beside itself.
            for _, file in ipairs(files) do
                if not os.isfile(parent .. "/" .. file) then
                    error("volta: Windows archive and pre-extracted " .. file .. " are both missing")
                end
            end
            fs.mkdir_p(dir)
            for _, file in ipairs(files) do
                os.mv(parent .. "/" .. file, dir .. "/" .. file)
            end
        end
    else
        local extracted = normalized:gsub("%.tar%.gz$", "")
        if os.isdir(extracted) then
            local dst_parent = dir:match("^(.*)/[^/]+$")
            if dst_parent then fs.mkdir_p(dst_parent) end
            os.mv(extracted, dir)
        elseif os.isfile(archive) then
            fs.mkdir_p(dir)
            system.exec(string.format([[tar -xzf "%s" -C "%s"]], normalized, dir))
        else
            error("volta: neither archive nor extracted directory exists: " .. archive)
        end
        for _, file in ipairs(files) do
            system.exec(string.format([[chmod +x "%s"]], dir .. "/" .. file))
        end
    end

    return payload.require(files)
end

function config()
    xvm.add("volta", { bindir = pkginfo.install_dir() })
    log.info("volta: registered the Volta CLI only; setup is not run and node/npm/yarn/pnpm are not registered")
    return true
end

function uninstall()
    xvm.remove("volta")
    return true
end
