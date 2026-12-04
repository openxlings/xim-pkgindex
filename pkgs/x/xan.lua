-- Official 0.61.0 archives contain only xan (POSIX) or xan.exe (Windows).
-- Linux x86_64 uses static musl; aarch64 GNU needs GLIBC_2.39 and libgcc_s.
-- Windows imports VCRUNTIME140.dll, supplied app-locally by xim:vcruntime.
package = {
    spec = "2",
    name = "xan",
    description = "The CSV magician: process and analyze tabular data from the command line",
    homepage = "https://github.com/medialab/xan",
    authors = {"medialab"},
    licenses = {"Unlicense"},
    repo = "https://github.com/medialab/xan",
    docs = "https://github.com/medialab/xan#readme",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "tools", "data"},
    keywords = {"csv", "data", "table", "filter", "rust"},
    programs = {"xan"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/medialab/xan/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/medialab/xan/releases/download/${tag}/xan-x86_64-unknown-linux-musl.tar.gz",
                        aarch64 = "https://github.com/medialab/xan/releases/download/${tag}/xan-aarch64-unknown-linux-gnu.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/medialab/xan/releases/download/${tag}/xan-x86_64-apple-darwin.tar.gz",
                        aarch64 = "https://github.com/medialab/xan/releases/download/${tag}/xan-aarch64-apple-darwin.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/medialab/xan/releases/download/${tag}/xan-x86_64-pc-windows-msvc.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            -- Dependencies are platform-wide; only the aarch64 binary uses them.
            deps = { runtime = {"xim:glibc@>=2.39", "xim:gcc-runtime@15.1.0"} },
            source = "https://github.com/medialab/xan/releases/download/${version}/xan-${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.61.0" },
            ["0.61.0"] = {
                arch_alias = {
                    x86_64 = "x86_64-unknown-linux-musl",
                    aarch64 = "aarch64-unknown-linux-gnu",
                },
                sha256 = {
                    x86_64 = "04e4bb7da4345a9e39cd64b1c91c5b48eab9986b0e53981d425fe0ddd6019dae",
                    aarch64 = "db1c275787927ea33ab923cc2031293e29c6782c7157931a7c13451b2813d25b",
                },
            },
        },
        macosx = {
            source = "https://github.com/medialab/xan/releases/download/${version}/xan-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "0.61.0" },
            ["0.61.0"] = {
                sha256 = {
                    x86_64 = "61c722c25a60530bf10cb12438fa89f7e4c4d81fa51a8db455c8144f417fcac0",
                    aarch64 = "2d04cf7f4edaefdb8a7ad87c0c4830327dedd7815bd51d7a4dc41590506ac21e",
                },
            },
        },
        windows = {
            deps = { runtime = {"xim:vcruntime"} },
            source = "https://github.com/medialab/xan/releases/download/${version}/xan-${arch}-pc-windows-msvc.zip",
            ["latest"] = { ref = "0.61.0" },
            ["0.61.0"] = {
                sha256 = {
                    x86_64 = "5f7bef4dcffbfb3a3a937ac180ed76cdf966cb13647251beffddb84d01c1ae54",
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

local function required_files()
    if tostring(pkginfo.install_file() or ""):lower():match("%.zip$") then
        local crt = pkginfo.dep_install_dir("xim:vcruntime")
        if not crt then return nil end
        local files = {"xan.exe"}
        for _, dll in ipairs(fs.files(crt .. "/bin") or {}) do
            files[#files + 1] = dll:gsub("\\", "/"):match("([^/]+)$")
        end
        if #files == 1 then return nil end
        return files
    end
    return {"xan"}
end

function installed()
    local files = required_files()
    return files ~= nil and payload.present(files)
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    if archive:lower():match("%.zip$") then
        payload.unpack{}
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                           "xan: missing xim:vcruntime dependency payload")
        for _, dll in ipairs(fs.files(crt .. "/bin") or {}) do
            os.cp(dll, dir)
        end
    else
        local parent = archive:gsub("\\", "/"):match("^(.*)/[^/]+$") or "."
        os.tryrm(dir)
        fs.mkdir_p(dir)
        -- Flat archives share the download directory: never move that directory.
        if os.isfile(archive) then
            shell.exec({"tar", "-xzf", archive, "-C", dir})
        elseif os.isfile(parent .. "/xan") then
            os.mv(parent .. "/xan", dir .. "/xan")
        else
            error("xan: missing archive and extracted executable beside " .. archive)
        end
        shell.exec({"chmod", "+x", dir .. "/xan"})
    end
    payload.require(assert(required_files(), "xan: missing dependency runtime files"))
    return true
end

function config()
    xvm.add("xan", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("xan")
    return true
end
