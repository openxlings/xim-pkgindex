-- Amber compiles concise high-level scripts to portable shell scripts.
-- The upstream version is explicitly 0.6.0-alpha (not a stable compiler).
-- SHA256 and the flat executable-only archive layouts were verified locally.
package = {
    spec = "2",
    name = "amber",
    description = "A high-level programming language that compiles to Bash",
    homepage = "https://amber-lang.com/",
    repo = "https://github.com/amber-lang/amber",
    docs = "https://docs.amber-lang.com/",
    authors = { "amber-lang contributors" },
    licenses = { "LGPL-3.0" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "alpha",
    categories = { "development", "programming-languages" },
    keywords = { "amber", "bash", "compiler", "shell" },
    programs = { "amber" },
    xvm_enable = true,
    ci = { mirror = true },
    -- Manual updates: pinned updater c60835a1 reports policy-required because
    -- this upstream publishes alpha tags, not matching stable/numeric tags.
    xpm = {
        linux = {
            source = "https://github.com/amber-lang/amber/releases/download/${version}/amber-linux-musl-${arch}.tar.xz",
            ["latest"] = { ref = "0.6.0-alpha" },
            ["0.6.0-alpha"] = {
                sha256 = {
                    x86_64 = "14062fdc6f1652ed8c1230c24f912e23a78a3bb7e8ae396790019e4f02cbc9f5",
                    aarch64 = "62376350e96bd05b662edda724e88ab510196fbf61ebced83473a5af5c1c0c67",
                },
            },
        },
        macosx = {
            source = "https://github.com/amber-lang/amber/releases/download/${version}/amber-macos-${arch}.tar.xz",
            ["latest"] = { ref = "0.6.0-alpha" },
            ["0.6.0-alpha"] = {
                sha256 = {
                    x86_64 = "48c5c703f04006db5d096a89736940ff18109cc835710fa7db438e80f226ee27",
                    aarch64 = "584f29a4956edabbb57f53a8a5d61be606733105810b173d20fe1844567e85ad",
                },
            },
        },
        windows = {
            deps = { runtime = { "xim:vcruntime" } },
            source = "https://github.com/amber-lang/amber/releases/download/${version}/amber-windows-${arch}.tar.xz",
            ["latest"] = { ref = "0.6.0-alpha" },
            ["0.6.0-alpha"] = {
                sha256 = {
                    x86_64 = "7f9e1c43e1ddee1106712438dd24adae78d385fe51fbdd5c9fe46a1922fe677e",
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
import("xim.pkgindex.winpath")

local function runtime_dlls()
    local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
        "amber: xim:vcruntime payload directory is unavailable")
    local dlls = fs.files(crt .. "/bin")
    assert(dlls and #dlls > 0, "amber: no provider DLLs in " .. crt .. "/bin")
    return dlls
end

local function required_files(windows)
    local files = { windows and "amber.exe" or "amber" }
    if windows then
        for _, dll in ipairs(runtime_dlls()) do
            files[#files + 1] = assert(dll:match("([^/\\]+)$"))
        end
    end
    return files
end

function installed()
    if payload.present{ "amber" } then return true end
    if not payload.present{ "amber.exe" } then return false end
    return payload.present(required_files(true))
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    local exe = archive:find("amber%-windows%-") and "amber.exe" or "amber"
    -- The archives are flat; unpack only this archive, not the shared cache.
    os.tryrm(dir)
    fs.mkdir_p(dir)
    if exe == "amber.exe" then
        local systemroot = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
        -- Pin Windows bsdtar; MSYS GNU tar misreads C: paths as remote hosts.
        -- exec-quoting-ok: Windows must see the system tar executable unquoted.
        system.exec(string.format('%s\\System32\\tar.exe -xJf "%s" -C "%s"',
            systemroot, winpath.native(archive), winpath.native(dir)))
        -- The official PE imports VCRUNTIME140.dll; deploy from its provider,
        -- not from a machine-wide redistributable or a bundled stale runtime.
        for _, dll in ipairs(runtime_dlls()) do
            assert(os.isfile(dll), "amber: missing provider DLL: " .. dll)
            os.cp(dll, dir)
        end
    else
        system.exec(string.format('tar -xJf "%s" -C "%s"', archive, dir))
    end
    payload.require(required_files(exe == "amber.exe"))
    return true
end

function config()
    xvm.add("amber", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("amber")
    return true
end
