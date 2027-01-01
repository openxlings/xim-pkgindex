package = {
    spec = "2",
    homepage = "https://github.com/esp-rs/espflash",

    name = "espflash",
    description = "espflash: write firmware to Espressif chips (ESP32 family) over a serial port",

    maintainers = {"https://github.com/esp-rs/espflash/graphs/contributors"},
    licenses = {"Apache-2.0", "MIT"},
    repo = "https://github.com/esp-rs/espflash",
    docs = "https://github.com/esp-rs/espflash/blob/main/espflash/README.md",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"embedded", "flash", "riscv", "xtensa"},
    keywords = {"espflash", "esp32", "esp32c3", "esp32s3", "espressif",
                "serial", "flash", "firmware", "embedded"},

    -- Upstream's release also has `cargo-espflash`, a Cargo subcommand, as a
    -- separate archive. It is not part of this package.
    programs = {"espflash"},
    xvm_enable = true,

    -- The serial port is not set up by the package: on Linux a user needs
    -- access to /dev/ttyUSB* or /dev/ttyACM* (usually through a group such as
    -- `dialout` or `uucp`).
    extensions = {
        autoupdate = {
            source = "https://github.com/esp-rs/espflash/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/esp-rs/espflash/releases/download/v${version}/espflash-x86_64-unknown-linux-musl.zip",
                            aarch64 = "https://github.com/esp-rs/espflash/releases/download/v${version}/espflash-aarch64-unknown-linux-musl.zip",
                        },
                        macosx = {
                            x86_64 = "https://github.com/esp-rs/espflash/releases/download/v${version}/espflash-x86_64-apple-darwin.zip",
                            aarch64 = "https://github.com/esp-rs/espflash/releases/download/v${version}/espflash-aarch64-apple-darwin.zip",
                        },
                        windows = {
                            x86_64 = "https://github.com/esp-rs/espflash/releases/download/v${version}/espflash-x86_64-pc-windows-msvc.zip",
                        },
                    },
                },
            },
        },
    },

    -- The asset names are Rust target triples, carried in `arch_alias`.
    -- Upstream publishes no win32-arm64 asset.
    xpm = {
        linux = {
            -- The musl builds are statically linked (x86_64: static-pie,
            -- aarch64: static), so there is no dependency.
            source = {
                GLOBAL = "https://github.com/esp-rs/espflash/releases/download/v${version}/espflash-${arch_alias}.zip",
                CN = "https://gitcode.com/xlings-res-1/espflash/releases/download/${version}/espflash-${arch_alias}.zip",
            },
            ["latest"] = { ref = "4.7.0" },
            ["4.7.0"] = {
                arch_alias = { x86_64 = "x86_64-unknown-linux-musl",
                               aarch64 = "aarch64-unknown-linux-musl" },
                sha256 = {
                    x86_64  = "a9bf20c76ab42d0d4330bbc33707c4424d5541f5129149d889dbfa8dab476910",
                    aarch64 = "a2081c002f6050a287007a93ba01cdd4c9d111181b69d5ddf7bdb71d33841c65",
                },
                revision = 1,
                floor = 0,
            },
        },
        macosx = {
            -- Links libSystem, libobjc, libiconv and system frameworks only.
            source = {
                GLOBAL = "https://github.com/esp-rs/espflash/releases/download/v${version}/espflash-${arch_alias}.zip",
                CN = "https://gitcode.com/xlings-res-1/espflash/releases/download/${version}/espflash-${arch_alias}.zip",
            },
            ["latest"] = { ref = "4.7.0" },
            ["4.7.0"] = {
                arch_alias = { x86_64 = "x86_64-apple-darwin",
                               aarch64 = "aarch64-apple-darwin" },
                sha256 = {
                    x86_64  = "3e3ca415f15f58000d351ca8dd22137c2d04384a8153f65b831553074601ee03",
                    aarch64 = "4313a4cf3e05036d4e1d8edeef938a11661eb5b9ba5759cabbf48ad4f6fbc180",
                },
                revision = 1,
                floor = 0,
            },
        },
        windows = {
            -- espflash.exe imports VCRUNTIME140.dll; its other imports are
            -- Windows' own.
            deps = {
                runtime = { "xim:vcruntime" },
            },
            source = {
                GLOBAL = "https://github.com/esp-rs/espflash/releases/download/v${version}/espflash-${arch_alias}.zip",
                CN = "https://gitcode.com/xlings-res-1/espflash/releases/download/${version}/espflash-${arch_alias}.zip",
            },
            ["latest"] = { ref = "4.7.0" },
            ["4.7.0"] = {
                arch_alias = { x86_64 = "x86_64-pc-windows-msvc" },
                sha256 = {
                    x86_64 = "2b10333e4f4f1a26024259b0cc1942ba17f27b3c530621c6111f4c10ac70213e",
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

local function program()
    return is_host("windows") and "espflash.exe" or "espflash"
end

-- The zip holds the program alone, with no top-level directory: it is beside
-- the archive, or in a directory named like the archive.
local function extracted_program()
    local archive = tostring(pkginfo.install_file())
    for _, dir in ipairs({ (archive:gsub("%.zip$", "")), path.directory(archive) }) do
        local candidate = path.join(dir, program())
        if fs.is_file(candidate) then
            return candidate
        end
    end
    raise("espflash: no " .. program() .. " beside " .. archive)
end

function install()
    local source = extracted_program()
    local bindir = path.join(pkginfo.install_dir(), "bin")
    fs.remove(pkginfo.install_dir())
    fs.mkdir(bindir)

    local target = path.join(bindir, program())
    fs.move(source, target)
    if not is_host("windows") then
        fs.chmod(target, "+x")
    else
        -- App-local deployment of the VC++ runtime.
        local crt = pkginfo.dep_install_dir("xim:vcruntime")
        if not crt then
            raise("espflash: the payload of xim:vcruntime is missing")
        end
        for _, dll in ipairs(fs.files(path.join(crt, "bin")) or {}) do
            os.cp(dll, bindir)
        end
    end

    if not fs.is_file(target) then
        raise("espflash: bin/" .. program() .. " was not placed")
    end
    return true
end

function config()
    xvm.add("espflash", { bindir = path.join(pkginfo.install_dir(), "bin") })
    return true
end

function uninstall()
    xvm.remove("espflash")
    return true
end
