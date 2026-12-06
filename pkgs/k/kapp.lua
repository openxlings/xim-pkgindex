package = {
    spec = "2",
    name = "kapp",
    description = "Deploy and manage Kubernetes applications with a dependency-aware diff",
    homepage = "https://carvel.dev/kapp/",
    authors = {"Carvel Authors"},
    maintainers = {"carvel-dev"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/carvel-dev/kapp",
    docs = "https://carvel.dev/kapp/docs/",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "kubernetes"},
    keywords = {"kapp", "carvel", "kubernetes", "deployment", "diff"},
    programs = {"kapp"},
    xvm_enable = true,
    ci = { mirror = true },

    -- Upstream raw executables; no archive extraction or mirror is needed.
    extensions = {
        autoupdate = {
            source = "https://github.com/carvel-dev/kapp/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/carvel-dev/kapp/releases/download/${tag}/kapp-linux-amd64",
                            aarch64 = "https://github.com/carvel-dev/kapp/releases/download/${tag}/kapp-linux-arm64",
                        },
                        macosx = {
                            x86_64 = "https://github.com/carvel-dev/kapp/releases/download/${tag}/kapp-darwin-amd64",
                            aarch64 = "https://github.com/carvel-dev/kapp/releases/download/${tag}/kapp-darwin-arm64",
                        },
                        windows = {
                            x86_64 = "https://github.com/carvel-dev/kapp/releases/download/${tag}/kapp-windows-amd64.exe",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/carvel-dev/kapp/releases/download/v${version}/kapp-linux-${arch_alias}",
            ["latest"] = { ref = "0.66.2" },
            ["0.66.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "48122dc249e48f8c92e2b3613fb4672950aaef2570248655fbede4c4d57b08a3",
                    aarch64 = "3c2fc725afee527a0e38b4da55e41bdddf608d27a1ee830c29ba566132366fcb",
                },
            },
        },
        macosx = {
            source = "https://github.com/carvel-dev/kapp/releases/download/v${version}/kapp-darwin-${arch_alias}",
            ["latest"] = { ref = "0.66.2" },
            ["0.66.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e93b89fbd1a15495725119bb4a0fd70b98efaa206532f9c8398ad4ad7a05c8aa",
                    aarch64 = "80fedd817c6df60253ba73b1f3d15a87daba5d401113cd74b2332899036a5a93",
                },
            },
        },
        windows = {
            -- The release has no Windows ARM64 executable.
            source = "https://github.com/carvel-dev/kapp/releases/download/v${version}/kapp-windows-${arch_alias}.exe",
            ["latest"] = { ref = "0.66.2" },
            ["0.66.2"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "13e430858479a68bee76bae1edc1049431b2ef200f20a8917bd62173d0875608",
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

local function executable()
    return os.getenv("OS") == "Windows_NT" and "kapp.exe" or "kapp"
end

function installed()
    return payload.present{ executable() }
end

function install()
    local source = pkginfo.install_file()
    if not os.isfile(source) then
        error("kapp: downloaded executable missing at " .. tostring(source))
    end
    local dir = pkginfo.install_dir()
    fs.mkdir_p(dir)
    local target = dir .. "/" .. executable()
    os.mv(source, target)
    if executable() == "kapp" then
        shell.exec({ "chmod", "+x", target })
    end
    return payload.require{ executable() }
end

function config()
    xvm.add("kapp", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("kapp")
    return true
end
