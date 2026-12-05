package = {
    spec = "2",
    name = "shell2http",
    description = "Expose shell commands as HTTP endpoints for development and automation",
    homepage = "https://github.com/msoap/shell2http",
    repo = "https://github.com/msoap/shell2http",
    docs = "https://github.com/msoap/shell2http#readme",
    authors = { "Serhii Mudryk" },
    licenses = { "MIT" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "network" },
    keywords = { "http", "shell", "automation" },
    programs = { "shell2http" },
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/msoap/shell2http/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/msoap/shell2http/releases/download/${tag}/shell2http_${version}_linux_amd64.tar.gz",
                        aarch64 = "https://github.com/msoap/shell2http/releases/download/${tag}/shell2http_${version}_linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/msoap/shell2http/releases/download/${tag}/shell2http_${version}_darwin_amd64.tar.gz",
                        aarch64 = "https://github.com/msoap/shell2http/releases/download/${tag}/shell2http_${version}_darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/msoap/shell2http/releases/download/${tag}/shell2http_${version}_windows_amd64.zip",
                        aarch64 = "https://github.com/msoap/shell2http/releases/download/${tag}/shell2http_${version}_windows_arm64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/msoap/shell2http/releases/download/v${version}/shell2http_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.18.0" },
            ["1.18.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "3ed8190f54bcb545087545d2eeded54088f826a4b32937559548f09607ae0769",
                    aarch64 = "e2fb1bc107ef69e61167996c3db08e1e1564761545d8570f26b744b5f4b15d81",
                },
            },
        },
        macosx = {
            source = "https://github.com/msoap/shell2http/releases/download/v${version}/shell2http_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.18.0" },
            ["1.18.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "11cd1ea55fa39b4281b6b3e482ae815e0f2f13c0ef905e6e681c69667182f22b",
                    aarch64 = "fd00c138aa43be1aa8c4453e8439eb1b706e11419831f60601135ded63eeaf37",
                },
            },
        },
        windows = {
            source = "https://github.com/msoap/shell2http/releases/download/v${version}/shell2http_${version}_windows_${arch_alias}.zip",
            ["latest"] = { ref = "1.18.0" },
            ["1.18.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "47b6e20f6cc1c76746675ad9e60570f11b20b251cf026d4d3efbfd0091aa7f9d",
                    aarch64 = "a9ac0215aa3c997369cd8d08234e5506100c20d5348addb3bf94d21c429ed30d",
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
    return { exe, "LICENSE", "README.md", "shell2http.1" }
end

function installed()
    return payload.present(required_files("shell2http"))
        or payload.present(required_files("shell2http.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    local windows = archive:match("%.zip$") ~= nil
    if windows then
        payload.unpack{}
    else
        -- These archives are flat: do not move the shared extraction directory.
        os.tryrm(dir)
        fs.mkdir_p(dir)
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
    end
    payload.require(required_files(windows and "shell2http.exe" or "shell2http"))
    return true
end

function config()
    xvm.add("shell2http", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("shell2http")
    return true
end
