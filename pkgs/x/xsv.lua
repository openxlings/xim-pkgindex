-- xsv's archived upstream publishes x86_64 binaries only for these platforms.
-- Release 0.13.0 archives contain just xsv (or xsv.exe), at the archive root.
-- SHA256 values were calculated from the official release downloads; this old
-- release has no published checksums or GitHub asset digests. Windows uses the
-- GNU build, whose imports are all Windows system DLLs (no VC++ runtime).
-- Updates remain manual because BurntSushi/xsv is archived.
package = {
    spec = "2",
    name = "xsv",
    description = "Fast CSV command-line toolkit for selecting, searching, joining and analysing data",
    homepage = "https://github.com/BurntSushi/xsv",
    repo = "https://github.com/BurntSushi/xsv",
    docs = "https://github.com/BurntSushi/xsv#readme",
    authors = { "Andrew Gallant" },
    licenses = { "MIT", "Unlicense" },
    type = "package",
    archs = { "x86_64" },
    status = "stable",
    categories = { "tools", "cli", "data" },
    keywords = { "csv", "data", "search", "statistics" },
    programs = { "xsv" },
    xvm_enable = true,
    ci = { mirror = true },
    xpm = {
        linux = {
            source = "https://github.com/BurntSushi/xsv/releases/download/${version}/xsv-${version}-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "0.13.0" },
            ["0.13.0"] = { sha256 = {
                x86_64 = "d36b1be0f008d6597c2437e764fbe720eb7557f8980e0b03ca709e1020b5c52b",
            } },
        },
        macosx = {
            source = "https://github.com/BurntSushi/xsv/releases/download/${version}/xsv-${version}-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "0.13.0" },
            ["0.13.0"] = { sha256 = {
                x86_64 = "cbc1aa5f078ee3435ecb997e93afe6e3a03c5852393553cd2801000397cc269d",
            } },
        },
        windows = {
            source = "https://github.com/BurntSushi/xsv/releases/download/${version}/xsv-${version}-${arch}-pc-windows-gnu.zip",
            ["latest"] = { ref = "0.13.0" },
            ["0.13.0"] = { sha256 = {
                x86_64 = "c66b491a15d3b7cb9aae87c874d9479c3bbf28c882618d1775f2ee7377cda7fd",
            } },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    local windows = os.getenv("OS") == "Windows_NT"
        or tostring(pkginfo.install_file()):match("%.zip$") ~= nil
    return { windows and "xsv.exe" or "xsv" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local parent = archive:match("^(.*)/[^/]+$") or "."
    local exe = required_files()[1]
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    if archive:match("%.zip$") then
        payload.unpack{}
    elseif os.isfile(archive) then
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
    else
        -- The client may already have extracted and removed the flat tarball.
        os.mv(parent .. "/" .. exe, dir .. "/" .. exe)
    end
    payload.require(required_files())
    return true
end

function config()
    xvm.add("xsv", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("xsv")
    return true
end
