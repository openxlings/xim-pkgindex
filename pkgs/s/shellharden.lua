-- Official v4.3.2 archives, each verified against its upstream SHA512 sidecar.
-- SHA256 values below are computed from those verified bytes.
-- Linux uses static musl builds. All archives contain only the root executable;
-- upstream does not publish a Windows aarch64 binary for this release.
-- Windows imports VCRUNTIME140.dll, supplied app-locally by xim:vcruntime.
package = {
    spec = "2",
    name = "shellharden",
    description = "Corrective shell syntax highlighter and quoting transformer",
    homepage = "https://github.com/anordal/shellharden",
    repo = "https://github.com/anordal/shellharden",
    docs = "https://github.com/anordal/shellharden/blob/master/README.md",
    maintainers = {"anordal"},
    licenses = {"MPL-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "development"},
    keywords = {"shell", "bash", "quoting", "syntax-highlighting"},
    programs = {"shellharden"},
    xvm_enable = true,

    xpm = {
        linux = {
            source = "https://github.com/anordal/shellharden/releases/download/v${version}/shellharden-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "4.3.2" },
            ["4.3.2"] = {
                sha256 = {
                    x86_64 = "270527e7cb76f39d980914d93b235ff056bfda22bb85de53469c7f2d42bf3751",
                    aarch64 = "299a1922ab716e23f960024aca1cdacaf485d3d932b6d65033deb6ea3606fe26",
                },
            },
        },
        macosx = {
            source = "https://github.com/anordal/shellharden/releases/download/v${version}/shellharden-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "4.3.2" },
            ["4.3.2"] = {
                sha256 = {
                    x86_64 = "6996f9d05fcc4fccfba3aac068552d38b2b08c99e51e5e15c3f8beab207e4baf",
                    aarch64 = "4279643d791619f7ce4a3fbdedb0cefd51916cd5d64b2956cb1e69df744678ec",
                },
            },
        },
        windows = {
            deps = { runtime = {"xim:vcruntime"} },
            source = "https://github.com/anordal/shellharden/releases/download/v${version}/shellharden-${arch}-pc-windows-msvc.zip",
            ["latest"] = { ref = "4.3.2" },
            ["4.3.2"] = {
                sha256 = {
                    x86_64 = "cf08b4d13b1a3b34046d83ea8cf13b4fcf8a99b103a83d74283921c9c45a2e9f",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    if tostring(pkginfo.install_file()):lower():match("%.zip$") then
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                           "shellharden: xim:vcruntime payload directory is missing")
        local files = { "shellharden.exe" }
        local runtime_files = fs.files(crt .. "/bin")
        assert(#runtime_files > 0, "shellharden: xim:vcruntime file inventory is empty")
        for _, src in ipairs(runtime_files) do
            assert(os.isfile(src), "shellharden: runtime provider file is missing: " .. src)
            files[#files + 1] = assert(src:gsub("\\", "/"):match("([^/]+)$"))
        end
        return files, runtime_files
    end
    return { "shellharden" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local files, runtime_files = required_files()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    if runtime_files then
        -- Flat Windows zip: the shared helper uses System32's bsdtar.
        payload.unpack{}
        for i, src in ipairs(runtime_files) do
            os.cp(src, pkginfo.install_dir() .. "/" .. files[i + 1])
        end
    else
        -- The framework pre-extracts flat tarballs beside the archive.
        local parent = archive:match("^(.*)/[^/]+$") or "."
        local dir = pkginfo.install_dir()
        fs.mkdir_p(dir)
        os.mv(parent .. "/shellharden", dir .. "/shellharden")
    end
    return payload.require(files)
end

function config()
    xvm.add("shellharden", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("shellharden")
    return true
end
