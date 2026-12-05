-- Official flat release archives contain grpcui (grpcui.exe on Windows) and LICENSE.
package = {
    spec = "2",
    name = "grpcui",
    description = "Interactive web UI for gRPC, launched from the command line",
    homepage = "https://github.com/fullstorydev/grpcui",
    authors = {"FullStory, Inc."},
    maintainers = {"fullstorydev"},
    licenses = {"MIT"},
    repo = "https://github.com/fullstorydev/grpcui",
    docs = "https://github.com/fullstorydev/grpcui#readme",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "tools"},
    keywords = {"grpc", "protobuf", "rpc", "web", "cli"},
    programs = {"grpcui"},
    xvm_enable = true,
    xpm = {
        linux = {
            source = "https://github.com/fullstorydev/grpcui/releases/download/v${version}/grpcui_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.5.4" },
            ["1.5.4"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "c5393203248854b2f6eda054bfaf55b6b26f248a45c8a2c8df7f43bd007396ff",
                    aarch64 = "6d61052378ffbfad038d6cda614ebc2b75b5fe1b35e678c29b6c682ef40c994f",
                },
            },
        },
        macosx = {
            source = "https://github.com/fullstorydev/grpcui/releases/download/v${version}/grpcui_${version}_osx_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.5.4" },
            ["1.5.4"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "aab61c729815ab6266b18731c07a79f07de3f1cf5a5715c85ced0139ef908caa",
                    aarch64 = "ca66b65aa4e4df03b7cbbb299dbae55f368c9f301b74c52cbafdbf861dce5aed",
                },
            },
        },
        windows = {
            source = "https://github.com/fullstorydev/grpcui/releases/download/v${version}/grpcui_${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "1.5.4" },
            ["1.5.4"] = {
                arch_alias = { x86_64 = "x86_64" },
                sha256 = {
                    x86_64 = "24defc5a97266759239f0672090540a6b6963fce5f21ec450f27d165dc652ab8",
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

function installed()
    return payload.present({ "grpcui", "LICENSE" })
        or payload.present({ "grpcui.exe", "LICENSE" })
end

function install()
    local archive = tostring(pkginfo.install_file() or ""):gsub("\\", "/")
    local parent = archive:match("^(.*)/[^/]+$") or "."
    local dir = pkginfo.install_dir()
    local is_windows = archive:match("%.zip$") ~= nil
    local exe = is_windows and "grpcui.exe" or "grpcui"

    os.tryrm(dir)
    if os.isfile(parent .. "/" .. exe) then
        fs.mkdir_p(dir)
        for _, file in ipairs({ exe, "LICENSE" }) do
            if os.isfile(parent .. "/" .. file) then
                os.mv(parent .. "/" .. file, dir .. "/" .. file)
            end
        end
    elseif is_windows then
        payload.unpack{}
    else
        error("grpcui: extracted executable not found in " .. parent)
    end
    if not is_windows then
        system.exec(string.format('chmod +x "%s"', dir .. "/" .. exe))
    end
    payload.require({ exe, "LICENSE" })
    return true
end

function config()
    xvm.add("grpcui", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("grpcui")
    return true
end
