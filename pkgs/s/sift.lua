-- Official v0.9.2 archives are flat and include LICENSE, README.md, and sift.
package = {
    spec = "2",
    name = "sift",
    description = "Fast, flexible command-line text search tool",
    homepage = "https://sift-tool.org",
    authors = {"Sven Taute and contributors"},
    maintainers = {"svent"},
    licenses = {"GPL-3.0"},
    repo = "https://github.com/svent/sift",
    docs = "https://github.com/svent/sift/blob/master/README.md",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools"},
    keywords = {"sift", "search", "grep", "regex"},
    programs = {"sift"},
    xvm_enable = true,
    xpm = {
        linux = {
            source = "https://github.com/svent/sift/releases/download/v${version}/sift_${version}_Linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.9.2" },
            ["0.9.2"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "909596d8445ec840e3451c4e09052c74c26ae9b8503b1fb095033c0521efd29f",
                    aarch64 = "11a2341abeaa67d78c9ecfce37293e01e32ae6c757f9b200ea051c27f09ed436",
                },
            },
        },
        macosx = {
            source = "https://github.com/svent/sift/releases/download/v${version}/sift_${version}_Darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.9.2" },
            ["0.9.2"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "5077b9a39ca687805dfeb2daabba647f37491d27795ba2e584fe41124abfc1f4",
                    aarch64 = "a5280f58fd0ced814498e102c293f993cadbdcd941aa86332a92b3efea9cbbe8",
                },
            },
        },
        windows = {
            source = "https://github.com/svent/sift/releases/download/v${version}/sift_${version}_Windows_${arch_alias}.zip",
            ["latest"] = { ref = "0.9.2" },
            ["0.9.2"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "3ddcc65ffb90381019e6bcf0f928ecc116f299aa6a45badfae2f44317f85381c",
                    aarch64 = "53963032dc69d54448d3225415746ad140638e4768db48805dac9005877bc333",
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
    return {exe, "LICENSE", "README.md"}
end

function installed()
    return payload.present(required_files("sift"))
        or payload.present(required_files("sift.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    if archive:match("%.zip$") then
        payload.unpack{}
        payload.require(required_files("sift.exe"))
    else
        local parent = archive:match("^(.*)/[^/]+$") or "."
        local dir = pkginfo.install_dir()
        fs.mkdir_p(dir)
        for _, file in ipairs(required_files("sift")) do
            os.mv(parent .. "/" .. file, dir .. "/" .. file)
        end
        payload.require(required_files("sift"))
    end
    return true
end

function config()
    xvm.add("sift", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("sift")
    return true
end
