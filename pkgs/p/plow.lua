-- Official v1.4.0 archives are flat: plow[.exe], LICENSE and README.md.
-- Installation never starts a benchmark, web UI or browser.
package = {
    spec = "2",
    name = "plow",
    description = "HTTP benchmarking tool with real-time terminal statistics and optional web charts",
    homepage = "https://github.com/six-ddc/plow",
    repo = "https://github.com/six-ddc/plow",
    docs = "https://github.com/six-ddc/plow#usage",
    authors = {"six-ddc"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "development", "tools"},
    keywords = {"plow", "http", "benchmark", "load-testing", "go"},
    programs = {"plow"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/six-ddc/plow/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/six-ddc/plow/releases/download/${tag}/plow_${version}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/six-ddc/plow/releases/download/${tag}/plow_${version}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/six-ddc/plow/releases/download/${tag}/plow_${version}_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/six-ddc/plow/releases/download/${tag}/plow_${version}_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/six-ddc/plow/releases/download/${tag}/plow_${version}_windows_amd64.tar.gz",
                        aarch64 = "https://github.com/six-ddc/plow/releases/download/${tag}/plow_${version}_windows_arm64.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/six-ddc/plow/releases/download/v${version}/plow_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.4.0" },
            ["1.4.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "9827ce2615e090e6805351a81d9d5597843154107772973489aa6dd8f35fd164",
                    aarch64 = "5fecc6e1724b081ca2c3afc99f02218a132e6ae545dcc5eb64e5fa94b353c035",
                },
            },
        },
        macosx = {
            source = "https://github.com/six-ddc/plow/releases/download/v${version}/plow_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.4.0" },
            ["1.4.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "748dc0296959e23c87d11965fd6d6429d244aee91fd106dac666942159458a29",
                    aarch64 = "18011f7f8565ccc9e2efc829cc2b5979fc11af93e5885e61391879ff40f05d5f",
                },
            },
        },
        windows = {
            source = "https://github.com/six-ddc/plow/releases/download/v${version}/plow_${version}_windows_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.4.0" },
            ["1.4.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "b617dc04c8aef6039fa249119c668a207145a8350b99b45a6257c7769ce19967",
                    aarch64 = "09e58db86079f7cc9c94d2f9077c161421cd80ff1241bf01fd95f6edae0f5293",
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
    return { is_windows() and "plow.exe" or "plow", "LICENSE", "README.md" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then error("plow: install_file is empty") end
    local dir = pkginfo.install_dir()
    local files = required_files()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    -- These tarballs have no enclosing directory for payload.unpack to move.
    -- Extract only this archive, not the shared flat download directory.
    if os.isfile(archive) then
        if is_windows() then
            local root = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
            -- exec-quoting-ok: System32 tar avoids MSYS drive-letter parsing.
            system.exec(root .. "\\System32\\tar.exe -xzf " .. shell.quote(winpath.native(archive))
                .. " -C " .. shell.quote(winpath.native(dir)))
        else
            shell.exec({"tar", "-xzf", archive, "-C", dir})
        end
    else
        -- Older clients can remove the archive after flat extraction.
        local parent = archive:gsub("\\", "/"):match("^(.*)/[^/]+$") or "."
        for _, file in ipairs(files) do
            if not os.isfile(parent .. "/" .. file) then
                error("plow: missing extracted file " .. parent .. "/" .. file)
            end
            os.mv(parent .. "/" .. file, dir .. "/" .. file)
        end
    end
    if not is_windows() then shell.exec({"chmod", "+x", dir .. "/plow"}) end
    payload.require(files)
    return true
end

function config()
    xvm.add("plow", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("plow")
    return true
end
