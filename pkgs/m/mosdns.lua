-- Official v5.3.4 ZIPs are flat: mosdns[.exe], LICENSE, README.md, config.yaml.
-- All five SHA256s match the release assets' GitHub digests and downloaded bytes.
-- Source headers specify GPL version 3 or later; preserve the complete LICENSE.
-- Linux amd64/arm64 are static ELF; Darwin links only system libraries and
-- Windows amd64 imports only kernel32.dll. No packaged runtime is required.

package = {
    spec = "2",
    name = "mosdns",
    description = "Modular DNS forwarder with configurable matching and response plugins",
    homepage = "https://github.com/IrineSistiana/mosdns",
    authors = {"IrineSistiana"},
    licenses = {"GPL-3.0-or-later"},
    repo = "https://github.com/IrineSistiana/mosdns",
    docs = "https://irine-sistiana.gitbook.io/mosdns-wiki/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "tools"},
    keywords = {"mosdns", "dns", "forwarder", "server"},
    programs = {"mosdns"},
    xvm_enable = true,
    ci = { mirror = true },

    -- Only official GLOBAL assets; upstream has no Windows arm64 release.
    extensions = {
        autoupdate = {
            source = "https://github.com/IrineSistiana/mosdns/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/IrineSistiana/mosdns/releases/download/${tag}/mosdns-linux-amd64.zip",
                        aarch64 = "https://github.com/IrineSistiana/mosdns/releases/download/${tag}/mosdns-linux-arm64.zip",
                    },
                    macosx = {
                        x86_64 = "https://github.com/IrineSistiana/mosdns/releases/download/${tag}/mosdns-darwin-amd64.zip",
                        aarch64 = "https://github.com/IrineSistiana/mosdns/releases/download/${tag}/mosdns-darwin-arm64.zip",
                    },
                    windows = {
                        x86_64 = "https://github.com/IrineSistiana/mosdns/releases/download/${tag}/mosdns-windows-amd64.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/IrineSistiana/mosdns/releases/download/v${version}/mosdns-linux-${arch_alias}.zip",
            ["latest"] = { ref = "5.3.4" },
            ["5.3.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "3abcc73080789eb1ccca78dab5049b85ac1e9b8f865ab60158a527b77cd72e85",
                    aarch64 = "82d80a1a21606fca0bc6b65ac6f90d30cff6bb4a19a6ab6a246cf247dbb78bc0",
                },
            },
        },
        macosx = {
            source = "https://github.com/IrineSistiana/mosdns/releases/download/v${version}/mosdns-darwin-${arch_alias}.zip",
            ["latest"] = { ref = "5.3.4" },
            ["5.3.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "1b1486b691287cfa8042313744068b688b80709ce4993a1827ffc9643b8809d1",
                    aarch64 = "5aab6391ef1735ee35ee3c6f6b4e1518d38c2643ca4cb6fb4d537c7f617dd1f5",
                },
            },
        },
        windows = {
            source = "https://github.com/IrineSistiana/mosdns/releases/download/v${version}/mosdns-windows-${arch_alias}.zip",
            ["latest"] = { ref = "5.3.4" },
            ["5.3.4"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "3d55b6647e632ad86a1d86e7cf21b96bb63adfde3b4ffdc098c9af79381638ca",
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
    return { exe, "LICENSE", "README.md", "config.yaml" }
end

function installed()
    return payload.present(required_files("mosdns"))
        or payload.present(required_files("mosdns.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    local normalized = archive:gsub("\\", "/")
    local is_win = normalized:find("-windows-", 1, true) ~= nil
    local exe = is_win and "mosdns.exe" or "mosdns"
    if is_win then
        payload.unpack {}
    else
        local parent = normalized:match("^(.*)/[^/]+$") or "."
        os.tryrm(dir)
        fs.mkdir_p(dir)
        for _, file in ipairs(required_files(exe)) do
            local source = parent .. "/" .. file
            if not os.isfile(source) then
                error("mosdns: missing extracted file " .. source)
            end
            os.mv(source, dir .. "/" .. file)
        end
        system.exec(string.format('chmod +x "%s/mosdns"', dir))
    end
    return payload.require(required_files(exe))
end

function config()
    xvm.add("mosdns", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("mosdns")
    return true
end
