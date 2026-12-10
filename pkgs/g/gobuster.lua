package = {
    spec = "2",
    name = "gobuster",
    description = "Directory, file, DNS and virtual-host enumeration tool written in Go",
    homepage = "https://github.com/OJ/gobuster",
    repo = "https://github.com/OJ/gobuster",
    docs = "https://github.com/OJ/gobuster#readme",
    authors = {"OJ Reeves", "Christian Mehlmauer"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "security"},
    keywords = {"gobuster", "enumeration", "dns", "security"},
    programs = {"gobuster"},
    xvm_enable = true,

    -- Official release archives; no unverified regional mirror is advertised.
    -- Linux binaries are static Go ELFs with no interpreter or dynamic section.
    xpm = {
        linux = {
            source = "https://github.com/OJ/gobuster/releases/download/v${version}/gobuster_Linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "3.8.2" },
            ["3.8.2"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "c8a8c6a966eeb011d682a0ef2305a3e3a86b8b3fabe744350c00a766cc0f8021",
                    aarch64 = "84b175ae5ae770efddb3e675b0e24e56ef0f484a0d751beff0b0629e52c7f4da",
                },
            },
        },
        macosx = {
            source = "https://github.com/OJ/gobuster/releases/download/v${version}/gobuster_Darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "3.8.2" },
            ["3.8.2"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "f98ff2425bb1fda031556e1459ee86160a539464274a785cb203524fc8121df3",
                    aarch64 = "dc37fdfcb67db44e90f54db785218e2ed4ba4fe7552979f9032c6cc8df93d94e",
                },
            },
        },
        windows = {
            source = "https://github.com/OJ/gobuster/releases/download/v${version}/gobuster_Windows_${arch_alias}.zip",
            ["latest"] = { ref = "3.8.2" },
            ["3.8.2"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "677abe8e56c5455804225ad2264dc6e9981e99673ef3ccd6a2fa2af8a2e92aba",
                    aarch64 = "14ca560d798c200f264498f5f7598020fc6c42c47ae752258862cd71c7a70a24",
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

local function required_files(windows)
    return { windows and "gobuster.exe" or "gobuster", "LICENSE", "README.md" }
end

function installed()
    return payload.present(required_files(false)) or payload.present(required_files(true))
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local parent = archive:match("^(.*)/[^/]+$") or "."
    local windows = archive:match("%.zip$") ~= nil
    local files = required_files(windows)
    local dir = pkginfo.install_dir()

    if os.isfile(parent .. "/" .. files[1]) then
        os.tryrm(dir)
        fs.mkdir_p(dir)
        for _, file in ipairs(files) do
            if os.isfile(parent .. "/" .. file) then
                os.mv(parent .. "/" .. file, dir .. "/" .. file)
            end
        end
    elseif windows then
        payload.unpack{}
    else
        error("gobuster: extracted binary not found in " .. parent)
    end

    if not windows then
        system.exec(string.format('chmod +x "%s/gobuster"', dir))
    end
    return payload.require(files)
end

function config()
    xvm.add("gobuster", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("gobuster")
    return true
end
