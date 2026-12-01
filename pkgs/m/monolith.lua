-- The upstream CLI saves a page and its assets as one self-contained HTML file.
-- Official v2.12.0 bare executables, verified against GitHub release digests:
-- Linux x86_64/aarch64 need GLIBC_2.34, libm and libgcc_s; seal bin/ against
-- the declared providers. macOS binaries use system libraries/frameworks.
-- Windows x86_64 imports VCRUNTIME140.dll; supply it app-local, not via PATH.
-- The GUI and ARM32 binaries are intentionally outside this package's scope.
package = {
    spec = "2",
    name = "monolith",
    description = "Save web pages and their assets as a single HTML or MHTML file",
    homepage = "https://github.com/Y2Z/monolith",
    licenses = {"0BSD"},
    repo = "https://github.com/Y2Z/monolith",
    docs = "https://github.com/Y2Z/monolith#readme",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "tools", "web"},
    keywords = {"html", "mhtml", "offline", "archive", "web"},
    programs = {"monolith"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/Y2Z/monolith/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/Y2Z/monolith/releases/download/${tag}/monolith-cli-linux-x86_64",
                            aarch64 = "https://github.com/Y2Z/monolith/releases/download/${tag}/monolith-cli-linux-aarch64",
                        },
                        macosx = {
                            x86_64 = "https://github.com/Y2Z/monolith/releases/download/${tag}/monolith-cli-macos-x86_64-apple-darwin",
                            aarch64 = "https://github.com/Y2Z/monolith/releases/download/${tag}/monolith-cli-macos-aarch64-apple-darwin",
                        },
                        windows = {
                            x86_64 = "https://github.com/Y2Z/monolith/releases/download/${tag}/monolith-cli.exe",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            deps = { runtime = {"xim:glibc@>=2.34", "xim:gcc-runtime@>=15.1.0"} },
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/monolith
                GLOBAL = "https://github.com/Y2Z/monolith/releases/download/v${version}/monolith-cli-linux-${arch}",
                CN = "https://gitcode.com/xlings-res/monolith/releases/download/${version}/monolith-cli-linux-${arch}",
            },
            ["latest"] = { ref = "2.12.0" },
            ["2.12.0"] = { sha256 = {
                x86_64 = "5d6db497e19b51db0c95362b41c966d2e4b18ecd415795f7ac2d324fd5adbcf6",
                aarch64 = "1933940d489c730e8a665dd81681bc6f3f4f3c6265dc3b3066765503626d0389",
            },
            revision = 1,
        },
        },
        macosx = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/monolith
                GLOBAL = "https://github.com/Y2Z/monolith/releases/download/v${version}/monolith-cli-macos-${arch}-apple-darwin",
                CN = "https://gitcode.com/xlings-res/monolith/releases/download/${version}/monolith-cli-macos-${arch}-apple-darwin",
            },
            ["latest"] = { ref = "2.12.0" },
            ["2.12.0"] = { sha256 = {
                x86_64 = "fcb8261e2ab45ab047bf05336cc7f5cfc472afb2d821be1e309d630b676f891c",
                aarch64 = "2dc89a796d9c6932e7c7c7a6d58011ec7d99b9c6f454619283664e2aeb0148a9",
            },
            revision = 1,
        },
        },
        windows = {
            deps = { runtime = {"xim:vcruntime"} },
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/monolith
                GLOBAL = "https://github.com/Y2Z/monolith/releases/download/v${version}/monolith-cli.exe",
                CN = "https://gitcode.com/xlings-res/monolith/releases/download/${version}/monolith-cli.exe",
            },
            ["latest"] = { ref = "2.12.0" },
            ["2.12.0"] = { sha256 = {
                x86_64 = "ed21a1062e3c07f4bed05e4bfccaa872aa2a36ac07aa0eb0de807ea956953eed",
            },
            revision = 1,
        },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.selfcontain")
import("xim.pkgindex.shell")

local function windows_payload()
    local crt = pkginfo.dep_install_dir("xim:vcruntime")
    if not crt then return nil, nil end
    local dlls = fs.files(crt .. "/bin")
    if not dlls or #dlls == 0 then return nil, nil end
    local required = {"bin/monolith.exe"}
    for _, dll in ipairs(dlls) do
        required[#required + 1] = "bin/" .. dll:gsub("\\", "/"):match("([^/]+)$")
    end
    return dlls, required
end

function installed()
    if payload.present({"bin/monolith"}) then return true end
    if not payload.present({"bin/monolith.exe"}) then return false end
    local _, required = windows_payload()
    return required ~= nil and payload.present(required)
end

function install()
    local source = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    local is_win = source:lower():match("%.exe$") ~= nil
    local target = dir .. (is_win and "/bin/monolith.exe" or "/bin/monolith")
    os.tryrm(dir)
    fs.mkdir_p(dir .. "/bin")
    os.mv(source, target)
    if is_win then
        local dlls, required = windows_payload()
        assert(dlls, "monolith: xim:vcruntime payload or its DLLs are missing")
        for _, dll in ipairs(dlls) do
            os.cp(dll, dir .. "/bin")
        end
        payload.require(required)
    else
        payload.require({"bin/monolith"})
        shell.exec({"chmod", "+x", target})
        if source:find("-linux-", 1, true) then
            if type(selfcontain.seal) ~= "function" or not selfcontain.seal(dir, {"bin"}) then
                error("monolith: runtime sealing is unavailable; run xlings self update")
            end
        end
    end
    return true
end

function config()
    xvm.add("monolith", { bindir = pkginfo.install_dir() .. "/bin" })
    return true
end

function uninstall()
    xvm.remove("monolith")
    return true
end
