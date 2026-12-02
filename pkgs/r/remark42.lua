-- Install only the portable CLI and bundled documentation. No database,
-- configuration, service or listening socket is created by these hooks.
package = {
    spec = "2",
    name = "remark42",
    description = "Self-hosted commenting engine with local avatar migration utilities",
    homepage = "https://remark42.com",
    repo = "https://github.com/umputun/remark42",
    docs = "https://remark42.com/docs/",
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64", "x86"},
    status = "stable",
    categories = {"tools", "web"},
    keywords = {"comments", "server", "remark42"},
    programs = {"remark42"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/umputun/remark42/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/umputun/remark42/releases/download/${tag}/remark42.linux-amd64.tar.gz",
                        aarch64 = "https://github.com/umputun/remark42/releases/download/${tag}/remark42.linux-arm64.tar.gz",
                        x86 = "https://github.com/umputun/remark42/releases/download/${tag}/remark42.linux-386.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/umputun/remark42/releases/download/${tag}/remark42.darwin-amd64.tar.gz",
                        aarch64 = "https://github.com/umputun/remark42/releases/download/${tag}/remark42.darwin-arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/umputun/remark42/releases/download/${tag}/remark42.windows-amd64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/umputun/remark42/releases/download/v${version}/remark42.linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.18.0" },
            ["1.18.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64", x86 = "386" },
                sha256 = {
                    x86_64 = "0f7fa39f30e30123bbbeaf2956fc335ea13d7b5d6799cee20060a303be730d9a",
                    aarch64 = "8e1d25d2d3bcd4ba14c35f272b27f0dc5009f16e3660cbc69c81029a81945d85",
                    x86 = "8f56d8d9337c21e44cb0ae3b77fde537c912f972bbb3b6d65f2c7b3b607506e5",
                },
            },
        },
        macosx = {
            source = "https://github.com/umputun/remark42/releases/download/v${version}/remark42.darwin-${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.18.0" },
            ["1.18.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "ab4ab1722aafe1578809a1e5b402ee626df1209ce68a3bee6adcb5163a80285a",
                    aarch64 = "bf090799ce5b67e3d1338d11c1843f98f006e64142752d650e78d63e4d20cc5f",
                },
            },
        },
        windows = {
            source = "https://github.com/umputun/remark42/releases/download/v${version}/remark42.windows-${arch_alias}.zip",
            ["latest"] = { ref = "1.18.0" },
            ["1.18.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = { x86_64 = "3f54af340862f4b4c82c3804377cf79f7a9dec3e7a82d599ccf80f9c65cd4adc" },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.fs")
import("xim.pkgindex.payload")

local function required_files(exe)
    return { exe, "LICENSE", "README.md" }
end

function installed()
    return payload.present(required_files("remark42"))
        or payload.present(required_files("remark42.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local stem = archive:match("([^/]+)%.tar%.gz$") or archive:match("([^/]+)%.zip$")
    local suffix = archive:match("%.zip$") and ".exe" or ""
    local dir = pkginfo.install_dir()
    os.tryrm(dir)

    if suffix ~= "" then
        payload.unpack {}
    else
        local parent = archive:match("^(.*)/[^/]+$") or "."
        fs.mkdir_p(dir)
        for _, file in ipairs({ stem, "LICENSE", "README.md" }) do
            os.mv(parent .. "/" .. file, dir .. "/" .. file)
        end
    end

    os.mv(dir .. "/" .. stem .. suffix, dir .. "/remark42" .. suffix)
    return payload.require(required_files("remark42" .. suffix))
end

function config()
    xvm.add("remark42", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("remark42")
    return true
end
