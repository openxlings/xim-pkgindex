-- Official wheels contain native executables, not a Python runtime requirement.
-- Linux payloads are static (no PT_INTERP/DT_NEEDED); both Windows architectures
-- import VCRUNTIME140.dll. The macOS universal binary uses only system libraries.
package = {
    spec = "2",
    name = "py-spy",
    description = "Low-overhead sampling profiler for Python programs",
    homepage = "https://github.com/benfred/py-spy",
    repo = "https://github.com/benfred/py-spy",
    authors = {"Ben Frederickson"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "development"},
    keywords = {"python", "profiler", "flamegraph"},
    programs = {"py-spy"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/benfred/py-spy/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/benfred/py-spy/releases/download/${tag}/py_spy-${version}-py2.py3-none-manylinux1_x86_64.manylinux_2_5_x86_64.whl",
                        aarch64 = "https://github.com/benfred/py-spy/releases/download/${tag}/py_spy-${version}-py2.py3-none-manylinux2014_aarch64.manylinux_2_17_aarch64.whl",
                    },
                    macosx = "https://github.com/benfred/py-spy/releases/download/${tag}/py_spy-${version}-py2.py3-none-macosx_10_12_universal2.macosx_10_12_x86_64.macosx_11_0_arm64.whl",
                    windows = {
                        x86_64 = "https://github.com/benfred/py-spy/releases/download/${tag}/py_spy-${version}-py2.py3-none-win_amd64.whl",
                        aarch64 = "https://github.com/benfred/py-spy/releases/download/${tag}/py_spy-${version}-py2.py3-none-win_arm64.whl",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/benfred/py-spy/releases/download/v${version}/py_spy-${version}-py2.py3-none-${arch_alias}.whl",
            deps = { build = {"xim:7zip"} },
            ["latest"] = { ref = "0.4.4" },
            ["0.4.4"] = {
                arch_alias = {
                    x86_64 = "manylinux1_x86_64.manylinux_2_5_x86_64",
                    aarch64 = "manylinux2014_aarch64.manylinux_2_17_aarch64",
                },
                sha256 = {
                    x86_64 = "286a9ab113d255ffc10bf7e7fe2ae78c82d0dedb95259888e72935cdbd8f41d2",
                    aarch64 = "a91503bfd625a8ebb304f02ebfe34dd8a5e9873043e6e39138d310840cec18cb",
                },
            },
        },
        macosx = {
            source = "https://github.com/benfred/py-spy/releases/download/v${version}/py_spy-${version}-py2.py3-none-macosx_10_12_universal2.macosx_10_12_x86_64.macosx_11_0_arm64.whl",
            deps = { build = {"xim:7zip"} },
            ["latest"] = { ref = "0.4.4" },
            ["0.4.4"] = {
                sha256 = {
                    x86_64 = "d3d3acf5a0cfe7fa8f5b7101dc7d964832e6dc11b0e81877270a071b8ffd6ba0",
                    aarch64 = "d3d3acf5a0cfe7fa8f5b7101dc7d964832e6dc11b0e81877270a071b8ffd6ba0",
                },
            },
        },
        windows = {
            source = "https://github.com/benfred/py-spy/releases/download/v${version}/py_spy-${version}-py2.py3-none-win_${arch_alias}.whl",
            deps = { runtime = {"xim:vcruntime"}, build = {"xim:7zip"} },
            ["latest"] = { ref = "0.4.4" },
            ["0.4.4"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "aaf9a921788fa48fcbc13068f8171af422eb2024888e70406a790fee3613555e",
                    aarch64 = "358c97827dfe53fb30e2068862367f3ee4bfacaec7a1ba37a184779a2a899dc3",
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
import("xim.pkgindex.shell")
import("xim.pkgindex.winpath")

local function required_files()
    local files = {"LICENSE", pkginfo.platform() == "windows" and "py-spy.exe" or "py-spy"}
    local runtime_files = {}
    if pkginfo.platform() == "windows" then
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"), "py-spy: missing xim:vcruntime")
        runtime_files = fs.files(crt .. "/bin")
        assert(#runtime_files > 0, "py-spy: empty xim:vcruntime inventory")
        for _, src in ipairs(runtime_files) do
            assert(os.isfile(src), "py-spy: missing runtime file " .. src)
            files[#files + 1] = assert(src:gsub("\\", "/"):match("([^/]+)$"))
        end
    end
    return files, runtime_files
end

function installed()
    return payload.present(required_files()) and pkginfo.version() or nil
end

function install()
    local files, runtime_files = required_files()
    local dir = pkginfo.install_dir()
    local sevenzip = assert(pkginfo.build_dep("7zip"), "py-spy: missing xim:7zip build dependency")
    local prefix = "py_spy-" .. pkginfo.version()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    local args = {
        sevenzip.path .. "/7zz", "e", "-tzip", "-y", "-o" .. dir,
        pkginfo.install_file(), prefix .. ".data/scripts/" .. files[2],
        prefix .. ".dist-info/licenses/LICENSE",
    }
    if pkginfo.platform() == "windows" then
        args[1] = winpath.native(sevenzip.path .. "/7z.exe")
        args[5] = "-o" .. winpath.native(dir)
        args[6] = winpath.native(pkginfo.install_file())
        system.exec("call " .. shell.join(args))
    else
        shell.exec(args)
        shell.exec({"chmod", "+x", dir .. "/py-spy"})
    end
    for i, src in ipairs(runtime_files) do
        os.cp(src, dir .. "/" .. files[i + 2])
    end
    return payload.require(files)
end

function config()
    xvm.add("py-spy", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("py-spy")
    return true
end
