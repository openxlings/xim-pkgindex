-- Flat official tarballs; Linux uses static musl builds.
package = {
    spec = "2",
    name = "cargo-generate",
    description = "Generate Rust projects from templates using Liquid placeholders",
    homepage = "https://cargo-generate.github.io/cargo-generate/",
    repo = "https://github.com/cargo-generate/cargo-generate",
    docs = "https://cargo-generate.github.io/cargo-generate/",
    licenses = {"MIT", "Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "development"},
    keywords = {"cargo", "rust", "template", "scaffold", "liquid"},
    programs = {"cargo-generate"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/cargo-generate/cargo-generate/releases",
            resources = { GLOBAL = { url = {
                linux = {
                    x86_64 = "https://github.com/cargo-generate/cargo-generate/releases/download/${tag}/cargo-generate-${tag}-x86_64-unknown-linux-musl.tar.gz",
                    aarch64 = "https://github.com/cargo-generate/cargo-generate/releases/download/${tag}/cargo-generate-${tag}-aarch64-unknown-linux-musl.tar.gz",
                },
                macosx = {
                    x86_64 = "https://github.com/cargo-generate/cargo-generate/releases/download/${tag}/cargo-generate-${tag}-x86_64-apple-darwin.tar.gz",
                    aarch64 = "https://github.com/cargo-generate/cargo-generate/releases/download/${tag}/cargo-generate-${tag}-aarch64-apple-darwin.tar.gz",
                },
                windows = {
                    x86_64 = "https://github.com/cargo-generate/cargo-generate/releases/download/${tag}/cargo-generate-${tag}-x86_64-pc-windows-msvc.tar.gz",
                },
            } } },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/cargo-generate/cargo-generate/releases/download/v${version}/cargo-generate-v${version}-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "0.26.0" },
            ["0.26.0"] = { sha256 = {
                x86_64 = "20e5cc64a8bef8e37d657ca49c05f8be4ccda4ff0144ecbacfa694f4e46b791a",
                aarch64 = "1e43f1e5114b3d23d0c772519f74689337e951471811ac69d29cea0a594cc50f",
            } },
        },
        macosx = {
            source = "https://github.com/cargo-generate/cargo-generate/releases/download/v${version}/cargo-generate-v${version}-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "0.26.0" },
            ["0.26.0"] = { sha256 = {
                x86_64 = "429ba1e5630b9efadd645d51eac38c839eb53ca0a8fee626c1e9e0a849202ded",
                aarch64 = "1bec95b01ac7a5d43d2a8ece6d5a88e1ccb4066584ac9a59ff613a66364b2fe6",
            } },
        },
        windows = {
            deps = { runtime = {"xim:vcruntime"} },
            source = "https://github.com/cargo-generate/cargo-generate/releases/download/v${version}/cargo-generate-v${version}-${arch}-pc-windows-msvc.tar.gz",
            ["latest"] = { ref = "0.26.0" },
            ["0.26.0"] = { sha256 = {
                x86_64 = "4ac7ebfcd6fdfbd1cb671af793b90c022b8da19d5fe49ed1c539e640c2eb881e",
            } },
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
    local files = {"README.md", "LICENSE-MIT", "LICENSE-APACHE"}
    if os.getenv("OS") == "Windows_NT" then
        files[#files + 1] = "cargo-generate.exe"
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                           "cargo-generate: xim:vcruntime payload directory is missing")
        local runtime_files = fs.files(crt .. "/bin")
        assert(#runtime_files > 0, "cargo-generate: runtime provider inventory is empty")
        for _, src in ipairs(runtime_files) do
            assert(os.isfile(src), "cargo-generate: runtime provider file is missing: " .. src)
            files[#files + 1] = assert(src:gsub("\\", "/"):match("([^/]+)$"))
        end
        return files, runtime_files
    end
    files[#files + 1] = "cargo-generate"
    return files
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = pkginfo.install_file()
    local dir = pkginfo.install_dir()
    local files, runtime_files = required_files()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    if runtime_files then
        -- Windows tar.gz is flat; use Windows' tar, not Git/MSYS tar.
        local sysroot = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
        local systar = sysroot .. "\\System32\\tar.exe"
        -- exec-quoting-ok: cmd.exe must see the first executable token unquoted
        system.exec(string.format('%s -xf "%s" -C "%s"',
                                 systar, winpath.native(archive), winpath.native(dir)))
        for _, src in ipairs(runtime_files) do
            os.cp(src, dir)
        end
    else
        shell.exec({"tar", "-xzf", archive, "-C", dir})
        shell.exec({"chmod", "+x", dir .. "/cargo-generate"})
    end
    payload.require(files)
    return true
end

function config()
    -- Standalone usage needs no Rust installation. Cargo plugin usage needs Cargo;
    -- register only the plugin executable, never replace the user's cargo.
    xvm.add("cargo-generate", {bindir = pkginfo.install_dir()})
    return true
end

function uninstall()
    xvm.remove("cargo-generate")
    return true
end
