package = {
    spec = "2",
    homepage = "https://github.com/espressif/esptool",

    name = "esptool",
    description = "esptool: load, flash and inspect Espressif chips over a serial port, and share that port over the network",

    maintainers = {"https://github.com/espressif/esptool/graphs/contributors"},
    licenses = {"GPL-2.0-or-later"},
    repo = "https://github.com/espressif/esptool",
    docs = "https://docs.espressif.com/projects/esptool/",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"embedded", "flash", "riscv", "xtensa"},
    keywords = {"esptool", "esp32", "esp32c3", "esp32s3", "espressif", "serial", "flash",
                "load-ram", "rfc2217", "embedded"},

    -- esptool or `xim:espflash`: espflash 4.7.0 writes flash and loads into
    -- memory (`espflash flash --ram`) from an ELF file, on a serial port of
    -- this machine; its `--port` takes no `rfc2217://host:port`. esptool takes
    -- one, so it is the tool when the board is on another machine, which shares
    -- the port with `esp_rfc2217_server`.
    --
    -- `esp_rfc2217_server` listens on every address of the machine, with no
    -- authentication and no option to choose the address: who reaches its TCP
    -- port (2217) drives the serial port and resets the board.
    --
    -- `espefuse`, in upstream's archive too, is NOT registered: it burns the
    -- chip's eFuses, which nothing undoes. It stays in the payload's bin/.
    programs = {"esptool", "esp_rfc2217_server", "espsecure"},
    xvm_enable = true,

    -- Upstream's programs are PyInstaller one-file executables: each unpacks
    -- its Python into the temporary directory when it starts. No win32-arm64
    -- asset.
    xpm = {
        linux = {
            -- DT_NEEDED (readelf -d), glibc's own libraries apart: libz.so.1.
            deps = { "xim:glibc", "xim:zlib" },
            source = {
                GLOBAL = "https://github.com/espressif/esptool/releases/download/v${version}/esptool-v${version}-linux-${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res-3/esptool/releases/download/${version}/esptool-v${version}-linux-${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "5.7.0" },
            ["5.7.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "aarch64" },
                sha256 = {
                    x86_64  = "f35ac7ab299b1fcdcf2a583ef447705dcc2409c48ecf34178bb30587253b042b",
                    aarch64 = "fdfca2b662987d76c0c22acee8ef0f07cb57e2e3a54d374cf17409bc14778e07",
                },
                revision = 1,
                floor = 0,
            },
        },
        macosx = {
            -- Links libSystem and the system's libz.
            source = {
                GLOBAL = "https://github.com/espressif/esptool/releases/download/v${version}/esptool-v${version}-macos-${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res-3/esptool/releases/download/${version}/esptool-v${version}-macos-${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "5.7.0" },
            ["5.7.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64  = "a4774eb68d458e8159e3035fd0c4a18542b7fca5bd06482cf258b33f587a77a9",
                    aarch64 = "91ed98320f1f591ba9c2895bf3b85bdda1a64542447fc314547dbd67cd43623c",
                },
                revision = 1,
                floor = 0,
            },
        },
        windows = {
            -- The executables import Windows' own DLLs only; what Python needs
            -- is inside them.
            ["latest"] = { ref = "5.7.0" },
            ["5.7.0"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/espressif/esptool/releases/download/v5.7.0/esptool-v5.7.0-windows-amd64.zip",
                        CN = "https://gitcode.com/xlings-res-3/esptool/releases/download/5.7.0/esptool-v5.7.0-windows-amd64.zip",
                    },
                    sha256 = "c97911246149141eab535b3a6dd5367cd3c16ba17098bce27ac6af780708c9e9",
                },
                revision = 1,
                floor = 0,
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

-- Placed in bin/; the registered ones are `package.programs`.
local FILES = { "esptool", "esp_rfc2217_server", "espsecure", "espefuse" }

local function exe(name)
    return is_host("windows") and name .. ".exe" or name
end

function install()
    -- The archive is esptool-v<version>-<target> with the top directory
    -- esptool-<target>/.
    local archive = tostring(pkginfo.install_file())
    local target = path.filename(archive):gsub("%.tar%.gz$", ""):gsub("%.zip$", "")
    target = target:gsub("^esptool%-v[%d%.]+%-", "")
    local root = path.join(path.directory(archive), "esptool-" .. target)
    if not fs.is_file(path.join(root, exe("esptool"))) then
        raise("esptool: no " .. exe("esptool") .. " under " .. root)
    end

    local bindir = path.join(pkginfo.install_dir(), "bin")
    fs.remove(pkginfo.install_dir())
    fs.mkdir(bindir)
    for _, name in ipairs(FILES) do
        fs.move(path.join(root, exe(name)), path.join(bindir, exe(name)))
    end
    for _, name in ipairs({ "LICENSE", "README.md" }) do
        fs.move(path.join(root, name), path.join(pkginfo.install_dir(), name))
    end

    local required = {}
    for _, name in ipairs(package.programs) do
        required[#required + 1] = "bin/" .. exe(name)
    end
    payload.require(required)
    return true
end

function config()
    local bindir = path.join(pkginfo.install_dir(), "bin")
    xvm.add(package.name, { bindir = bindir })
    for _, name in ipairs(package.programs) do
        if name ~= package.name then
            xvm.add(name, { bindir = bindir, binding = package.name .. "@" .. pkginfo.version() })
        end
    end
    return true
end

function uninstall()
    for _, name in ipairs(package.programs) do
        xvm.remove(name)
    end
    return true
end
