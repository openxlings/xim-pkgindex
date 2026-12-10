package = {
    spec = "2",
    name = "v2ray",
    description = "V2Fly's modular network proxy core (command-line tools only)",
    homepage = "https://www.v2fly.org/",
    repo = "https://github.com/v2fly/v2ray-core",
    docs = "https://www.v2fly.org/en_US/",
    licenses = {"MIT"},
    maintainers = {"V2Fly Community"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "proxy"},
    keywords = {"v2fly", "v2ray", "vmess", "proxy"},
    programs = {"v2ray"},
    xvm_enable = true,

    -- Manually maintained: upstream's irregular platform names and .dgst
    -- checksums are reviewed together with each release's data-file layout.
    -- All hashes below match the official v5.53.0 zip.dgst SHA2-256 entries.
    xpm = {
        linux = {
            ["latest"] = { ref = "5.53.0" },
            ["5.53.0"] = {
                x86_64 = {
                    url = "https://github.com/v2fly/v2ray-core/releases/download/v5.53.0/v2ray-linux-64.zip",
                    sha256 = "6bbb8aee65a57d0b12599b4b7c842b3ad0daca4436e661d94015c447cb31b4fa",
                },
                aarch64 = {
                    url = "https://github.com/v2fly/v2ray-core/releases/download/v5.53.0/v2ray-linux-arm64-v8a.zip",
                    sha256 = "2bda03a3d6b93122cb418504dc1c9ada10f99ae6be58a1fcc4a5ca1a01e12a30",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "5.53.0" },
            ["5.53.0"] = {
                x86_64 = {
                    url = "https://github.com/v2fly/v2ray-core/releases/download/v5.53.0/v2ray-macos-64.zip",
                    sha256 = "73e907f20355a6be16e4090c5c3693404f0c56b48a00111160cfafc874e1f317",
                },
                aarch64 = {
                    url = "https://github.com/v2fly/v2ray-core/releases/download/v5.53.0/v2ray-macos-arm64-v8a.zip",
                    sha256 = "75d0b4bf571b33aff8fb3eacb4a7ff16061a2d227503d75c5247852ef0958b15",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "5.53.0" },
            ["5.53.0"] = {
                x86_64 = {
                    url = "https://github.com/v2fly/v2ray-core/releases/download/v5.53.0/v2ray-windows-64.zip",
                    sha256 = "46ee170d031ea3be79cc583e61e6335a612e4c87925deed2a7179b0a5fb79f60",
                },
                aarch64 = {
                    url = "https://github.com/v2fly/v2ray-core/releases/download/v5.53.0/v2ray-windows-arm64-v8a.zip",
                    sha256 = "163da0c80166f313fd73a36bc4faf16f43f4c25efe4625ce2bb55388d99fd36e",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.fs")
import("xim.libxpkg.system")
import("xim.pkgindex.payload")

local function required_files(windows)
    return {windows and "v2ray.exe" or "v2ray", "geoip.dat", "geosite.dat",
            "geoip-only-cn-private.dat", "LICENSE"}
end

-- The official binary zips omit LICENSE; preserve the upstream text from
-- https://github.com/v2fly/v2ray-core/blob/v5.53.0/LICENSE without an install-time download.
local LICENSE = [[The MIT License (MIT)

Copyright (c) 2015-2025 V2Fly Community

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
]]

function installed()
    return payload.present(required_files(false)) or payload.present(required_files(true))
end

function install()
    local archive = tostring(pkginfo.install_file())
    local normalized = archive:gsub("\\", "/")
    local parent = normalized:match("^(.*)/[^/]+$") or "."
    local windows = normalized:match("windows") ~= nil
    local files = required_files(windows)
    local dir = pkginfo.install_dir()

    if not os.isfile(dir .. "/" .. files[1]) then
        if windows then
            payload.unpack{}
        elseif os.isfile(archive) then
            fs.mkdir_p(dir)
            system.exec(string.format('unzip -q -o "%s" -d "%s"', archive, dir))
        else
            fs.mkdir_p(dir)
            for _, file in ipairs(files) do
                if file ~= "LICENSE" and os.isfile(parent .. "/" .. file) then
                    os.mv(parent .. "/" .. file, dir .. "/" .. file)
                end
            end
        end
    end

    -- Distribute data beside the binary, never install/activate service units
    -- or the example proxy configuration, and never fetch additional rules.
    os.tryrm(dir .. "/systemd")
    for _, file in ipairs({"config.json", "vpoint_vmess_freedom.json", "vpoint_socks_vmess.json"}) do
        os.tryrm(dir .. "/" .. file)
    end
    local license = assert(io.open(dir .. "/LICENSE", "wb"))
    assert(license:write(LICENSE))
    assert(license:close())
    if not windows then
        system.exec(string.format('chmod +x "%s/v2ray"', dir))
    end
    payload.require(files)
    return true
end

function config()
    xvm.add("v2ray", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("v2ray")
    return true
end
