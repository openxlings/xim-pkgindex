-- Delve's official v1.27.2 archives contain dlv[.exe], LICENSE, README.md
-- and CHANGELOG.md. All five hashes match upstream checksums.txt and bytes.
-- Linux amd64 needs glibc >=2.34; Linux arm64 is static. Windows arm64 is
-- not published. No debugger permissions, signing settings or profiles change.
package = {
    spec = "2",
    name = "delve",
    description = "Delve debugger for the Go programming language",
    homepage = "https://github.com/go-delve/delve",
    repo = "https://github.com/go-delve/delve",
    docs = "https://github.com/go-delve/delve/tree/master/Documentation",
    authors = {"The Delve Authors"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"development", "debugger", "tools"},
    keywords = {"dlv", "delve", "go", "golang", "debugger", "dap"},
    programs = {"dlv"},
    xvm_enable = true,
    ci = { mirror = true },

    -- Manually maintained: the updater is unavailable in the validation
    -- environment, so no unverified autoupdate declaration is included.
    xpm = {
        linux = {
            source = "https://github.com/go-delve/delve/releases/download/v${version}/dlv_${version}_linux_${arch_alias}.tar.gz",
            deps = {
                runtime = { "xim:glibc@>=2.34" },
                -- elfpatch stamps INTERP/RPATH with patchelf. Without a
                -- declared build dep it falls back to whatever patchelf is on
                -- the host PATH, and CI's 0.18.0 corrupts Go binaries that
                -- carry a PT_NOTE after PT_INTERP (dlv segfaults on exec).
                build = { "xim:patchelf@0.19.3" },
            },
            ["latest"] = { ref = "1.27.2" },
            ["1.27.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "30783eb68dc1598d965491cc97762270cd63ce13f09d0cac22faa7e3eafc1b9c",
                    aarch64 = "b2969e00711f905d189784654e485ea5bc6c2eaa8c5d3effcb646487f4e0bb2f",
                },
            },
        },
        macosx = {
            source = "https://github.com/go-delve/delve/releases/download/v${version}/dlv_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.27.2" },
            ["1.27.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "66992990307bd0328994960df0cbfa34ecfb16e9cd32f5cf6c83c34912e59cc3",
                    aarch64 = "c32fc68e11ff3820ba267ab12c96fa68e3804319f807fc5db4fba3b9d868df26",
                },
            },
        },
        windows = {
            source = "https://github.com/go-delve/delve/releases/download/v${version}/dlv_${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "1.27.2" },
            ["1.27.2"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "630b5b9b14c89becb1123790563111c70f7e0cf90820a666582ad1caba05dbd6",
                },
            },
        },
    },
}

-- Cross-compiled Linux arm64 has no PT_INTERP or DT_NEEDED entries.
local recipe_arch = (os.arch and os.arch())
if recipe_arch == "aarch64" or recipe_arch == "arm64" then
    package.xpm.linux.deps = nil
end

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

local function required_files()
    local windows = os.getenv("OS") == "Windows_NT"
        or pkginfo.install_dir():match("^[A-Za-z]:") ~= nil
    return { windows and "dlv.exe" or "dlv", "LICENSE", "README.md", "CHANGELOG.md" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = pkginfo.install_file()
    local dir = pkginfo.install_dir()
    local files = required_files()
    os.tryrm(dir)
    if os.isfile(archive) then
        if archive:match("%.zip$") then
            payload.unpack{}
        else
            fs.mkdir_p(dir)
            shell.exec({"tar", "-xzf", archive, "-C", dir})
        end
    else
        -- Older clients may remove the archive after extracting its flat files.
        local parent = archive:gsub("\\", "/"):match("^(.*)/[^/]+$") or "."
        fs.mkdir_p(dir)
        for _, file in ipairs(files) do
            if not os.isfile(parent .. "/" .. file) then
                error("dlv: missing extracted file " .. parent .. "/" .. file)
            end
            os.mv(parent .. "/" .. file, dir .. "/" .. file)
        end
    end
    payload.require(files)
    return true
end

function config()
    xvm.add("dlv", { bindir = pkginfo.install_dir() })
    -- The package name is not the executable; a group lets remove/use find it
    -- without creating a nonexistent `delve` executable shim.
    xvm.add("delve", { type = "group" })
    return true
end

function uninstall()
    xvm.remove("dlv")
    xvm.remove("delve")
    return true
end
