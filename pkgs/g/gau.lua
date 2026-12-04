-- Verified upstream v2.2.4 archives are flat: gau[.exe], LICENSE, README.md.
-- Linux amd64 requires glibc >= 2.34. No public targets are queried by tests.
package = {
    spec = "2",
    name = "gau",
    description = "Fetch known URLs from AlienVault, Wayback Machine, Common Crawl and URLScan",
    homepage = "https://github.com/lc/gau",
    authors = {"lc", "gau contributors"},
    licenses = {"MIT"},
    repo = "https://github.com/lc/gau",
    docs = "https://github.com/lc/gau#readme",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "security"},
    keywords = {"gau", "urls", "wayback", "reconnaissance"},
    programs = {"gau"},
    xvm_enable = true,
    xpm = {
        linux = {
            source = "https://github.com/lc/gau/releases/download/v${version}/gau_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.2.4" },
            ["2.2.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "10e2e248c37cafb0be3f6d2931125296b95cd4186066d596d47fa417237529a9",
                    aarch64 = "c194992df360d3a24e021c6dc5a5a0576cfd769be1d19cccb29adc1d3759637d",
                },
            },
        },
        macosx = {
            source = "https://github.com/lc/gau/releases/download/v${version}/gau_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.2.4" },
            ["2.2.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "03431aaa60e3efcd75235fcfa00f410088dfbf9fcc1eacdf39fa5a585090ee39",
                    aarch64 = "228b149beaa115f4bccff872bb85c01b7a2a740a01a4cdfb5a2c28950f806ab1",
                },
            },
        },
        windows = {
            source = "https://github.com/lc/gau/releases/download/v${version}/gau_${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "2.2.4" },
            ["2.2.4"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = { x86_64 = "46eac6d96c9479368d3006191611a33084f177fe4025efed985f40f4b7e51e64" },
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
        or pkginfo.install_dir():match("^[A-Za-z]:") ~= nil
    return { windows and "gau.exe" or "gau", "LICENSE", "README.md" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then error("gau: install_file is empty") end
    local dir = pkginfo.install_dir()
    local files = required_files()
    if files[1] == "gau.exe" then
        payload.unpack()
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        if os.isfile(archive) then
            shell.exec({"tar", "-xzf", archive, "-C", dir})
        else
            -- Older clients leave flat extracted files beside the download.
            local parent = archive:gsub("\\", "/"):match("^(.*)/[^/]+$") or "."
            for _, file in ipairs(files) do
                if not os.isfile(parent .. "/" .. file) then
                    error("gau: missing extracted file " .. parent .. "/" .. file)
                end
                os.mv(parent .. "/" .. file, dir .. "/" .. file)
            end
        end
        shell.exec({"chmod", "+x", dir .. "/gau"})
    end
    return payload.require(files)
end

function config()
    xvm.add("gau", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("gau")
    return true
end
