-- Official single-executable gzip streams on POSIX; a flat zip on Windows.
-- Manual updates verify the individual checksum sidecars and Linux armv8 ABI.
package = {
    spec = "2",
    name = "nali",
    description = "Offline IP geolocation and CDN annotation tool",
    type = "package",
    licenses = { "MIT" },
    repo = "https://github.com/zu1k/nali",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    programs = { "nali" },
    xvm_enable = true,
    ci = { mirror = true },

    xpm = {
        linux = {
            ["latest"] = { ref = "0.8.1" },
            ["0.8.1"] = {
                x86_64 = {
                    url = "https://github.com/zu1k/nali/releases/download/v0.8.1/nali-linux-amd64-v0.8.1.gz",
                    sha256 = "aaacda97a18d19678eb549b89b285adfe9eeddbb829e925ce92c7e41850fbc78",
                },
                aarch64 = {
                    url = "https://github.com/zu1k/nali/releases/download/v0.8.1/nali-linux-armv8-v0.8.1.gz",
                    sha256 = "ea28a481de825f86f8fa3d77dc0b91fccede99020511b7b2e3aca124beacb764",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "0.8.1" },
            ["0.8.1"] = {
                x86_64 = {
                    url = "https://github.com/zu1k/nali/releases/download/v0.8.1/nali-darwin-amd64-v0.8.1.gz",
                    sha256 = "a17d79855091d8ba3f1c6db1e8cffee127daaf8fd20838c5849b0e956c39d525",
                },
                aarch64 = {
                    url = "https://github.com/zu1k/nali/releases/download/v0.8.1/nali-darwin-arm64-v0.8.1.gz",
                    sha256 = "a7fbc3fbbfa49fefa0f5c11e12c10146d33f4d0b641f759fe32b7093359f7271",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "0.8.1" },
            ["0.8.1"] = {
                x86_64 = {
                    url = "https://github.com/zu1k/nali/releases/download/v0.8.1/nali-windows-amd64-v0.8.1.zip",
                    sha256 = "a0b1e1c157431708446b9d92ebd4690ab793012a408dfa0b76e02644d50b65c2",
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

function installed()
    return payload.present({ "nali" }) or payload.present({ "nali.exe" })
end

function install()
    local archive = tostring(pkginfo.install_file())
    local normalized = archive:gsub("\\", "/")
    local dir = pkginfo.install_dir()
    local is_win = normalized:match("%.zip$") ~= nil
    local exe = is_win and "nali.exe" or "nali"
    local target = dir .. "/" .. exe

    if is_win then
        -- Re-extract the flat archive into its own payload, not shared runtimedir.
        payload.unpack({})
        os.mv(dir .. "/nali-windows-amd64.exe", target)
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        local unpacked = normalized:gsub("%.gz$", "")
        if unpacked ~= normalized and os.isfile(unpacked) then
            os.mv(unpacked, target)
        else
            shell.exec({ "sh", "-c", 'gzip -dc "$1" > "$2"', "_", archive, target })
        end
        shell.exec({ "chmod", "+x", target })
    end

    return payload.require({ exe })
end

function config()
    xvm.add("nali", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("nali")
    return true
end
