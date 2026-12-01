-- Minimal upstream archives contain only cargo-binstall[.exe], without a wrapper
-- directory. SHA256 values were checked against GitHub's v1.29.0 asset digests.
-- Windows x64 needs an app-local MSVC runtime from xim:vcruntime.
-- Windows ARM64 awaits an ARM64 runtime provider; do not rely on a runner's CRT.
package = {
    spec = "2",
    name = "cargo-binstall",
    description = "Install Rust executables from prebuilt binaries",
    homepage = "https://github.com/cargo-bins/cargo-binstall",
    repo = "https://github.com/cargo-bins/cargo-binstall",
    docs = "https://github.com/cargo-bins/cargo-binstall/blob/main/README.md",
    licenses = {"GPL-3.0-only"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "package-manager"},
    keywords = {"cargo", "rust", "binstall", "binary", "cli"},
    programs = {"cargo-binstall"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/cargo-bins/cargo-binstall/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/cargo-bins/cargo-binstall/releases/download/${tag}/cargo-binstall-x86_64-unknown-linux-musl.tgz",
                            aarch64 = "https://github.com/cargo-bins/cargo-binstall/releases/download/${tag}/cargo-binstall-aarch64-unknown-linux-musl.tgz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/cargo-bins/cargo-binstall/releases/download/${tag}/cargo-binstall-x86_64-apple-darwin.zip",
                            aarch64 = "https://github.com/cargo-bins/cargo-binstall/releases/download/${tag}/cargo-binstall-aarch64-apple-darwin.zip",
                        },
                        windows = {
                            x86_64 = "https://github.com/cargo-bins/cargo-binstall/releases/download/${tag}/cargo-binstall-x86_64-pc-windows-msvc.zip",
                        },
                    },
                    required = true,
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/cargo-bins/cargo-binstall/releases/download/v${version}/cargo-binstall-${arch}-unknown-linux-musl.tgz",
            ["latest"] = { ref = "1.29.0" },
            ["1.29.0"] = { sha256 = {
                x86_64 = "c8e8f2b51819b8b58603d38419898a610b9e571182a3344afe5e728004c62609",
                aarch64 = "0c68315ba8b896fdcade22d1b570466a5c0f042bf16f7ca7f45a1cec6b47157f",
            } },
        },
        macosx = {
            source = "https://github.com/cargo-bins/cargo-binstall/releases/download/v${version}/cargo-binstall-${arch}-apple-darwin.zip",
            ["latest"] = { ref = "1.29.0" },
            ["1.29.0"] = { sha256 = {
                x86_64 = "8d48cf01932b414ca827e00c37b0aabcd583e3bed2d8aa0d0e860003dade4ea6",
                aarch64 = "f33afe9a60170a0c8771a72c1d007ec7893ac16fccf938ed876d2b132f6dbd2a",
            } },
        },
        windows = {
            deps = { runtime = {"xim:vcruntime"} },
            source = "https://github.com/cargo-bins/cargo-binstall/releases/download/v${version}/cargo-binstall-${arch}-pc-windows-msvc.zip",
            ["latest"] = { ref = "1.29.0" },
            ["1.29.0"] = { sha256 = {
                x86_64 = "31ac80fa69a258bf7b763693af63273f2b5beb8b836427649f75b5d4a6b30a95",
            } },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

local function required_files()
    if os.getenv("OS") == "Windows_NT" then
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                           "cargo-binstall: xim:vcruntime payload directory is missing")
        local runtime_files = fs.files(crt .. "/bin")
        assert(#runtime_files > 0, "cargo-binstall: runtime provider file inventory is empty")
        local files = {"cargo-binstall.exe"}
        for _, src in ipairs(runtime_files) do
            assert(os.isfile(src), "cargo-binstall: runtime provider file is missing: " .. src)
            files[#files + 1] = assert(src:gsub("\\", "/"):match("([^/]+)$"))
        end
        return files, runtime_files
    end
    return {"cargo-binstall"}
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local files, runtime_files = required_files()
    if runtime_files then
        -- Flat Windows zip: use the helper's absolute System32 tar.exe.
        payload.unpack{}
        for i, src in ipairs(runtime_files) do
            os.cp(src, pkginfo.install_dir() .. "/" .. files[i + 1])
        end
    else
        local dir = pkginfo.install_dir()
        os.tryrm(dir)
        fs.mkdir_p(dir)
        if archive:match("%.zip$") then
            shell.exec({"unzip", "-q", "-o", archive, "-d", dir})
        else
            shell.exec({"tar", "-xzf", archive, "-C", dir})
        end
        shell.exec({"chmod", "+x", dir .. "/cargo-binstall"})
    end
    payload.require(files)
    return true
end

function config()
    -- Cargo discovers cargo-binstall on PATH; cargo itself is never replaced.
    xvm.add("cargo-binstall", {bindir = pkginfo.install_dir()})
    return true
end

function uninstall()
    xvm.remove("cargo-binstall")
    return true
end
