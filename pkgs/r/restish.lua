package = {
    spec = "2",
    name = "restish",
    description = "CLI for interacting with REST-ish HTTP APIs",
    homepage = "https://rest.sh",
    repo = "https://github.com/rest-sh/restish",
    docs = "https://rest.sh/docs/",
    licenses = { "MIT" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools" },
    keywords = { "http", "rest", "api", "openapi" },
    programs = { "restish" },
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/rest-sh/restish/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/rest-sh/restish/releases/download/${tag}/restish-${version}-linux-amd64.tar.gz",
                        aarch64 = "https://github.com/rest-sh/restish/releases/download/${tag}/restish-${version}-linux-arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/rest-sh/restish/releases/download/${tag}/restish-${version}-darwin-amd64.tar.gz",
                        aarch64 = "https://github.com/rest-sh/restish/releases/download/${tag}/restish-${version}-darwin-arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/rest-sh/restish/releases/download/${tag}/restish-${version}-windows-amd64.zip",
                        aarch64 = "https://github.com/rest-sh/restish/releases/download/${tag}/restish-${version}-windows-arm64.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/rest-sh/restish/releases/download/v${version}/restish-${version}-linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.3.0" },
            ["2.3.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "5de24353560597562ffc99799ea79a0cd22c5f3cabbb3ffba3ff5e9b97473357",
                    aarch64 = "d55ae3ebd2a79e6fda8e0ea125eed2530eed60e27e61e3ffa243ae72ae973c91",
                },
            },
        },
        macosx = {
            source = "https://github.com/rest-sh/restish/releases/download/v${version}/restish-${version}-darwin-${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.3.0" },
            ["2.3.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "fbd4bf1aa2e741c59a54dd916554454b94b9b9638a0f32db78111d5f0d4f0e02",
                    aarch64 = "5dc8d53c319e044fbef01954f90ea59b13ff1b570e8a1382102b0c62e7e702d2",
                },
            },
        },
        windows = {
            source = "https://github.com/rest-sh/restish/releases/download/v${version}/restish-${version}-windows-${arch_alias}.zip",
            ["latest"] = { ref = "2.3.0" },
            ["2.3.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "8d9f468996c986a5ad49e53c5224fec9f86670328b05675a02891e3c4d54225b",
                    aarch64 = "ad44895f2ad7e45f69d6ccba5fe61995b127fd7a2ba55e68a92a2d6de916fd6a",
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

local function required_files(exe)
    return { exe, "LICENSE.md", "README.md" }
end

function installed()
    return payload.present(required_files("restish"))
        or payload.present(required_files("restish.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file() or ""):gsub("\\", "/")
    local dir = pkginfo.install_dir()
    local is_win = archive:match("%.zip$") ~= nil
    if is_win then
        payload.unpack{}
    else
        if archive == "" or not os.isfile(archive) then
            error("restish: archive not found: " .. archive)
        end
        os.tryrm(dir)
        fs.mkdir_p(dir)
        -- The official tarballs contain flat files, not an enclosing directory.
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
    end
    payload.require(required_files(is_win and "restish.exe" or "restish"))
    return true
end

function config()
    xvm.add("restish", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("restish")
    return true
end
