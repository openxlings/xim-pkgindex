-- dbpp (db++): SQLite-first ADBC database manager & CLI built with HuxerUI.
--
-- Tagged v0.4.12 ships portable archives for Linux x86_64 and aarch64,
-- a DMG for macOS aarch64, and a portable ZIP for Windows x86_64.
-- Linux v0.4.2 remains x86_64 only; prior release assets stay pinned.
--
-- `programs` is omitted deliberately (`{}`): `dbpp` defaults to launching the
-- desktop GUI and treats unrecognized positional arguments (such as Windows
-- CI's `/?` probe) as a file path, opening the GUI instead of exiting.
-- `config()` still registers `dbpp` via `xvm.add` (supporting `--version`,
-- `--help`, `doctor`, `driver`, `profile`, `tables`, `schema`, `rows`, `query`,
-- `exec`, `sql`).
package = {
    spec = "2",

    name = "dbpp",
    namespace = "farnaherry",
    description = "SQLite-first ADBC database manager built with HuxerUI and Lib-DataTable",
    homepage = "https://github.com/FarnaHerry/dbpp",
    authors = {"FarnaHerry"},
    maintainers = {"FarnaHerry"},
    licenses = {"MIT"},
    repo = "https://github.com/FarnaHerry/dbpp",
    docs = "https://github.com/FarnaHerry/dbpp#readme",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "dev",
    categories = {"app", "database", "tools"},
    keywords = {"dbpp", "db++", "sqlite", "adbc", "database", "huxerui", "cli"},

    programs = {},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/FarnaHerry/dbpp/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/FarnaHerry/dbpp/releases/download/${tag}/dbpp-${version}-linux-x86_64.tar.xz",
                            aarch64 = "https://github.com/FarnaHerry/dbpp/releases/download/${tag}/dbpp-${version}-linux-aarch64.tar.xz",
                        },
                        macosx = {
                            aarch64 = "https://github.com/FarnaHerry/dbpp/releases/download/${tag}/dbpp-${version}-macos-arm64.dmg",
                        },
                        windows = {
                            x86_64 = "https://github.com/FarnaHerry/dbpp/releases/download/${tag}/dbpp-${version}-windows-x86_64.zip",
                        },
                    },
                    required = true,
                },
            },
        },
    },

    xpm = {
        linux = {
            -- Direct DT_NEEDED soname providers measured across `dbpp` and
            -- `lib/*.so*` on Linux (`libadbc_driver_manager.so.113` and
            -- `libhuxerui.so` are bundled in `lib/` and reached via `$ORIGIN/lib`).
            -- Use indexed GTK4/GNOME/X11 runtime providers on both Linux
            -- architectures. Both 0.4.12 ELF payloads require GLIBC_2.38.
            deps = {
                runtime = {
                    "xim:glibc@>=2.38",
                    "xim:gcc-runtime@>=15.1.0",
                    "xim:gtk4@>=4.16",
                    "xim:pango@>=1.52",
                    "xim:gdk-pixbuf@>=2.44",
                    "xim:cairo@>=1.18.4",
                    "xim:graphene@>=1.10",
                    "xim:libepoxy@>=1.5",
                    "xim:fontconfig@>=2.15",
                    "xim:libsoup@>=3.0",
                    "xim:glib@>=2.88",
                    "xim:libX11@>=1.8",
                    "xim:harfbuzz@>=14.4.0",
                    "xim:freetype@>=2.13.2",
                    "xim:vulkan-loader@>=1.4.313",
                },
            },
            source = "https://github.com/FarnaHerry/dbpp/releases/download/v${version}/dbpp-${version}-linux-${arch}.${ext}",
            ["latest"] = { ref = "0.4.12" },
            ["0.4.12"] = {
                x86_64 = {
                    url = "https://github.com/FarnaHerry/dbpp/releases/download/v0.4.12/dbpp-0.4.12-linux-x86_64.tar.xz",
                    sha256 = "d40535b9fdce78e4c699bafb0d4e521c6f3828ccf220a5e87a64cb037c6b654b",
                },
                aarch64 = {
                    url = "https://github.com/FarnaHerry/dbpp/releases/download/v0.4.12/dbpp-0.4.12-linux-aarch64.tar.xz",
                    sha256 = "81ef7c8a3d3cbb0869334411d531b7a9007dde774fb8f63cd2c2402bf4565364",
                },
            },
            ["0.4.2"] = {
                x86_64 = {
                    url = "https://github.com/FarnaHerry/dbpp/releases/download/v0.4.2/dbpp-0.4.2-linux-x86_64.tar.gz",
                    sha256 = "510a95352142e06f71d3c2811ba0163c6006df8c03fc043a797f209c4c93ece3",
                },
            },
            ["0.2.3"] = {
                sha256 = {
                    x86_64 = "790d64127a3d7e4b0a9ed76f3d1f38eb193dbd55171da1be3d57d5ef5ce9183c",
                    aarch64 = "0641f3502632f5b04062622b7c5611d42e2d1533e97dab3c55c61857d5a9f883",
                },
            },
        },
        macosx = {
            source = "https://github.com/FarnaHerry/dbpp/releases/download/v${version}/dbpp-${version}-macos-${arch_alias}.${ext}",
            ["latest"] = { ref = "0.4.12" },
            ["0.4.12"] = {
                aarch64 = {
                    url = "https://github.com/FarnaHerry/dbpp/releases/download/v0.4.12/dbpp-0.4.12-macos-arm64.dmg",
                    sha256 = "63592331f1e88bfeafe29e2bb0028485ad408e098ed479dd5b97d2f9f2969e4f",
                },
            },
            ["0.4.2"] = {
                aarch64 = {
                    url = "https://github.com/FarnaHerry/dbpp/releases/download/v0.4.2/dbpp-0.4.2-macos-arm64.dmg",
                    sha256 = "5dafea7cce44b2a033c997e324c64ab6689172ea3c7ab1a33bc32b41a492e4f6",
                },
            },
            ["0.2.3"] = {
                arch_alias = { aarch64 = "arm64" },
                sha256 = {
                    aarch64 = "d703e238c2440fb3161f588947ffe487d119fe71b4dafff9575f7955eedcfbf3",
                },
            },
        },
        windows = {
            source = "https://github.com/FarnaHerry/dbpp/releases/download/v${version}/dbpp-${version}-windows-${arch}.${ext}",
            ["latest"] = { ref = "0.4.12" },
            ["0.4.12"] = {
                x86_64 = {
                    url = "https://github.com/FarnaHerry/dbpp/releases/download/v0.4.12/dbpp-0.4.12-windows-x86_64.zip",
                    sha256 = "ed11815d95d6cefd543c864ea3a6b3a7710706beb566f48b78fba889d20fc411",
                },
            },
            ["0.4.2"] = {
                x86_64 = {
                    url = "https://github.com/FarnaHerry/dbpp/releases/download/v0.4.2/dbpp-0.4.2-windows-x86_64.zip",
                    sha256 = "6d152cb810443ff66afb73996460b32e945f48140ed876dcc4a3e6a44f16b410",
                },
            },
            ["0.2.3"] = {
                sha256 = {
                    x86_64 = "61a508888d730b134f6d827133512194e330facd69b44cae5df144ba22ffc58d",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.selfcontain")

local function quote(value)
    return "'" .. value:gsub("'", "'\\''") .. "'"
end

local function chmod_x(file)
    if os.isfile(file) then
        system.exec(string.format('chmod +x "%s"', file))
    end
end

function installed()
    return payload.present({
            "dbpp",
            "lib/libhuxerui.so",
            "lib/libadbc_driver_manager.so.113",
            "lib/libadbc_driver_sqlite.so.113.0.0",
        })
        or payload.present({
            "dbpp.app/Contents/MacOS/dbpp",
            "dbpp.app/Contents/Frameworks/libhuxerui.dylib",
        })
        or payload.present({
            "dbpp.exe",
            "huxerui.dll",
            "adbc_driver_manager.dll",
            "adbc_driver_sqlite.dll",
        })
end

function install()
    local archive, dir = pkginfo.install_file(), pkginfo.install_dir()
    if archive:match("%.dmg$") then
        os.mkdir(dir)
        local mount = dir .. "/.mount"
        os.mkdir(mount)
        system.exec("/usr/bin/hdiutil attach -readonly -nobrowse -mountpoint " ..
            quote(mount) .. " " .. quote(archive))
        local ok, err = pcall(function()
            system.exec("/usr/bin/ditto " .. quote(mount .. "/dbpp.app") ..
                " " .. quote(dir .. "/dbpp.app"))
        end)
        system.exec("/usr/bin/hdiutil detach " .. quote(mount))
        os.tryrm(mount)
        if not ok then error(err) end
    else
        payload.unpack{ extracted = { "dbpp", "build-linux-x86_64", "build-linux-arm64", "build-macos-arm64" } }
    end

    if os.isfile(dir .. "/dbpp.exe") then
        payload.require({
            "dbpp.exe",
            "huxerui.dll",
            "adbc_driver_manager.dll",
            "adbc_driver_sqlite.dll",
            "dbpp.resources/huxerui/resources.bin",
        })
        return true
    end

    if os.isfile(dir .. "/dbpp.app/Contents/MacOS/dbpp") then
        chmod_x(dir .. "/dbpp.app/Contents/MacOS/dbpp")
        payload.require({
            "dbpp.app/Contents/MacOS/dbpp",
            "dbpp.app/Contents/Frameworks/libhuxerui.dylib",
            "dbpp.app/Contents/Frameworks/libadbc_driver_manager..dylib",
            "dbpp.app/Contents/Frameworks/libadbc_driver_sqlite..dylib",
            "dbpp.app/Contents/Resources/HuxerUI/huxerui/resources.bin",
        })
        return true
    end

    chmod_x(dir .. "/dbpp")
    payload.require({
        "dbpp",
        "lib/libhuxerui.so",
        "lib/libadbc_driver_manager.so.113",
        "lib/libadbc_driver_sqlite.so.113.0.0",
        "dbpp.resources/huxerui/resources.bin",
    })
    selfcontain.seal(dir, { "lib" })
    return true
end

function config()
    local dir = pkginfo.install_dir()
    if os.isfile(dir .. "/dbpp.exe") then
        xvm.add(package.name, { bindir = dir, alias = "dbpp.exe" })
    elseif os.isfile(dir .. "/dbpp.app/Contents/MacOS/dbpp") then
        xvm.add(package.name, { bindir = dir .. "/dbpp.app/Contents/MacOS" })
    else
        xvm.add(package.name, { bindir = dir })
    end
    return true
end

function uninstall()
    xvm.remove(package.name)
    return true
end
