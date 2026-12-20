package = {
    spec = "1",
    homepage = "https://winlibs.com",

    name = "mingw-gcc",
    description = "MinGW-w64 GCC for Windows (winlibs standalone build, UCRT runtime)",
    maintainers = {"winlibs (Brecht Sanders)"},
    licenses = {"GPL-3.0-with-GCC-exception"},
    repo = "https://github.com/brechtsanders/winlibs_mingw",
    docs = "https://winlibs.com",

    type = "package",
    archs = {"x86_64"},
    status = "stable",
    categories = {"compiler", "toolchain", "gcc", "mingw"},
    keywords = {"gcc", "g++", "mingw", "mingw-w64", "windows", "compiler"},

    xvm_enable = true,

    -- Mirrored at xlings-res/mingw-gcc (GLOBAL → github, CN → gitcode).
    -- Byte content is the upstream winlibs archive (POSIX threads, SEH,
    -- UCRT); only the top-level dir and archive name are renamed to the
    -- xlings-res convention:
    --   mingw-gcc-<ver>-windows-x86_64.zip
    --   └── mingw-gcc-<ver>-windows-x86_64/  (winlibs mingw64/)
    -- Self-contained: own binutils, CRT import libs and libstdc++
    -- (include/c++/<ver>/bits/std.cc → `import std` works). No deps.
    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/mingw-gcc/releases",
            resources = {
                GLOBAL = {
                    url = {
                        windows = {
                            x86_64 = "https://github.com/xlings-res/mingw-gcc/releases/download/${version}/mingw-gcc-${version}-windows-x86_64.zip",
                        },
                    },
                    required = true,
                },
                CN = {
                    url = {
                        windows = {
                            x86_64 = "https://gitcode.com/xlings-res/mingw-gcc/releases/download/${version}/mingw-gcc-${version}-windows-x86_64.zip",
                        },
                    },
                    required = true,
                },
            },
            verify = "sha256-sidecar",
        },
    },

    xpm = {
        windows = {
            ["latest"] = { ref = "16.1.0" },
            ["16.1.0"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "cfe6cd70eecc5c93f628ee1436545b3782a2ac17cac0fe5c4836b99185abe14f",
                },
            },
            ["16.2.0"] = {
                -- winlibs 16.2.0posix-23.1.3-14.0.0-ucrt-r3, the build
                -- without LLVM, renamed by tools/res/build.sh mingw-gcc.
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mingw-gcc/releases/download/16.2.0/mingw-gcc-16.2.0-windows-x86_64.zip",
                        CN     = "https://gitcode.com/xlings-res/mingw-gcc/releases/download/16.2.0/mingw-gcc-16.2.0-windows-x86_64.zip",
                    },
                    sha256 = "a041ba410b339a85cd4958acbf57de903f93be043b74e565971a30765f921c88",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.log")

local function is_registerable_bin(pathname)
    local name = path.filename(pathname)
    if name == nil or name == "" then
        return false
    end
    -- Only register executables; skip DLLs living in bin/.
    if name:sub(-4) == ".dll" then
        return false
    end
    return os.isfile(pathname)
end

-- The programs of bin/, each by its name without `.exe`: `gcc`, the name xim:gcc's entry for
-- Windows x86_64 chooses this package for and declares (xvm finds `gcc.exe` in bindir). `dir` is
-- cmd.exe's builtin and reads "/" as its switch, so the directory is given with backslashes
-- (path.join joins with "/"), as xim:llvm's recipe gives it.
local function collect_bin_apps(bindir)
    local apps = {}
    local f = io.popen('dir /b "' .. bindir:gsub("/", "\\") .. '" 2>nul')
    if f then
        for name in f:lines() do
            local clean = name:gsub("[\r\n]+$", "")
            if clean ~= "" then
                local filepath = path.join(bindir, clean)
                if is_registerable_bin(filepath) then
                    local program = clean:gsub("%.[eE][xX][eE]$", "")
                    table.insert(apps, program)
                end
            end
        end
        f:close()
    end
    table.sort(apps)
    return apps
end

function install()
    -- Asset layout: mingw-gcc-<ver>-windows-x86_64/ at archive top level.
    local inner = "mingw-gcc-" .. pkginfo.version() .. "-windows-x86_64"
    os.tryrm(pkginfo.install_dir())
    os.mv(inner, pkginfo.install_dir())
    return true
end

function config()
    local bindir = path.join(pkginfo.install_dir(), "bin")
    local binding = package.name .. "@" .. pkginfo.version()

    xvm.add(package.name)

    for _, app in ipairs(collect_bin_apps(bindir)) do
        xvm.add(app, {
            bindir = bindir,
            binding = binding,
        })
    end

    return true
end

function uninstall()
    local bindir = path.join(pkginfo.install_dir(), "bin")

    xvm.remove(package.name)

    for _, app in ipairs(collect_bin_apps(bindir)) do
        xvm.remove(app)
        -- The name a recipe before 2026.12.20 registered, with its `.exe`.
        xvm.remove(app .. ".exe")
    end

    return true
end
