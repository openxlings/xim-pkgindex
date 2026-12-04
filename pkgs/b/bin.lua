package = {
    spec = "2",
    name = "bin",
    description = "Effortless binary manager for downloading and updating release executables",
    type = "package",
    licenses = {"MIT"},
    repo = "https://github.com/marcosnils/bin",
    homepage = "https://github.com/marcosnils/bin",
    docs = "https://github.com/marcosnils/bin#usage",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools"},
    keywords = {"bin", "binary", "manager", "releases"},
    programs = {"bin"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/marcosnils/bin/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/marcosnils/bin/releases/download/${tag}/bin_${version}_linux_amd64",
                        aarch64 = "https://github.com/marcosnils/bin/releases/download/${tag}/bin_${version}_linux_arm64",
                    },
                    macosx = {
                        x86_64 = "https://github.com/marcosnils/bin/releases/download/${tag}/bin_${version}_darwin_amd64",
                        aarch64 = "https://github.com/marcosnils/bin/releases/download/${tag}/bin_${version}_darwin_arm64",
                    },
                    windows = {
                        x86_64 = "https://github.com/marcosnils/bin/releases/download/${tag}/bin_${version}_windows_amd64.exe",
                        aarch64 = "https://github.com/marcosnils/bin/releases/download/${tag}/bin_${version}_windows_arm64.exe",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/marcosnils/bin/releases/download/v${version}/bin_${version}_linux_${arch_alias}",
            ["latest"] = { ref = "0.30.0" },
            ["0.30.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "5fb80bf9741d7b7c01f3ac6768494c13067ccb215c6d5cdf2d0173b8ca111411",
                    aarch64 = "0b1529988f5fcaa1c0bacc1c9f422afed59dff28fbc9e0ef670d9fc22f2a57c1",
                },
            },
        },
        macosx = {
            source = "https://github.com/marcosnils/bin/releases/download/v${version}/bin_${version}_darwin_${arch_alias}",
            ["latest"] = { ref = "0.30.0" },
            ["0.30.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "263be42433ca12c24194f88778a16ac816849fd3ae17dcb873d78b1ac30366c9",
                    aarch64 = "d520366407b33cd5053f4b46e506a8edc5643ef56af3af8a1ca1fcc06e60b835",
                },
            },
        },
        windows = {
            source = "https://github.com/marcosnils/bin/releases/download/v${version}/bin_${version}_windows_${arch_alias}.exe",
            ["latest"] = { ref = "0.30.0" },
            ["0.30.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "9635b690fcab860e22acd651c3d42b7426d91e0a57ea9e041e49251ddeb216a3",
                    aarch64 = "9fa83a014745ab338d20201fc7ce2ca950eed65c2fc36afa9152df24fd855649",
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

local function executable_name()
    return tostring(pkginfo.install_file()):lower():match("%.exe$") and "bin.exe" or "bin"
end

function installed()
    return payload.present{ executable_name() }
end

function install()
    local src = pkginfo.install_file()
    local dir = pkginfo.install_dir()
    local exe = executable_name()
    local target = dir .. "/" .. exe
    if not os.isfile(src) then
        error("bin: downloaded binary is missing: " .. tostring(src))
    end
    fs.mkdir_p(dir)
    os.mv(src, target)
    if exe == "bin" then
        system.exec(string.format([[chmod +x "%s"]], target))
    end
    payload.require{ exe }
    return true
end

function config()
    xvm.add("bin", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("bin")
    return true
end
