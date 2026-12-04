package = {
    spec = "2",
    name = "hwatch",
    description = "Watch command output with history and interactive differences",
    homepage = "https://github.com/blacknon/hwatch",
    repo = "https://github.com/blacknon/hwatch",
    docs = "https://github.com/blacknon/hwatch#readme",
    authors = {"blacknon"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools"},
    keywords = {"watch", "diff", "history", "terminal"},
    programs = {"hwatch"},
    xvm_enable = true,
    -- Official upstream assets only; no CN mirror has been verified.
    extensions = {
        autoupdate = {
            source = "https://github.com/blacknon/hwatch/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/blacknon/hwatch/releases/download/${tag}/hwatch-${version}.x86_64-unknown-linux-musl.tar.gz",
                        aarch64 = "https://github.com/blacknon/hwatch/releases/download/${tag}/hwatch-${version}.aarch64-unknown-linux-musl.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/blacknon/hwatch/releases/download/${tag}/hwatch-${version}.x86_64-apple-darwin.tar.gz",
                        aarch64 = "https://github.com/blacknon/hwatch/releases/download/${tag}/hwatch-${version}.aarch64-apple-darwin.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/blacknon/hwatch/releases/download/${tag}/hwatch-${version}.x86_64-pc-windows-msvc.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/blacknon/hwatch/releases/download/${version}/hwatch-${version}.${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "0.4.2" },
            ["0.4.2"] = {
                sha256 = {
                    x86_64 = "9d1c6a61b1f04f9e1aa84fe18634a6296aa22061c62d39416a3fa23fba066803",
                    aarch64 = "bdb592e933274aa6437a3d9b45aa93d2be62292eab978f7e8612c12ed42b4a49",
                },
            },
        },
        macosx = {
            source = "https://github.com/blacknon/hwatch/releases/download/${version}/hwatch-${version}.${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "0.4.2" },
            ["0.4.2"] = {
                sha256 = {
                    x86_64 = "4fc27987fc1bbe85eacb3e62408d7ef60dcbeb65aadbf864b6b22b0348533e2e",
                    aarch64 = "85306d655e3579b8777056161616af5591cab626d4988710740d3dc91f5beb9a",
                },
            },
        },
        windows = {
            deps = { runtime = {"xim:vcruntime"} },
            source = "https://github.com/blacknon/hwatch/releases/download/${version}/hwatch-${version}.${arch}-pc-windows-msvc.zip",
            ["latest"] = { ref = "0.4.2" },
            ["0.4.2"] = {
                sha256 = { x86_64 = "58b284e3d808a9c916320996988d73625778d590bc90c6029327f7d86cd2a608" },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    if os.getenv("OS") == "Windows_NT" then
        return {"bin/hwatch.exe", "bin/vcruntime140.dll"}
    end
    return {"bin/hwatch", "man/hwatch.1", "completion/bash/hwatch-completion.bash",
            "completion/zsh/_hwatch", "completion/fish/hwatch.fish"}
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = pkginfo.install_file():gsub("\\", "/")
    local dir = pkginfo.install_dir()
    if os.getenv("OS") == "Windows_NT" then
        local extracted = archive:match("([^/]+)$"):gsub("%.zip$", "")
        payload.unpack({ extracted = extracted })
        fs.mkdir_p(dir .. "/bin")
        os.mv(dir .. "/target/x86_64-pc-windows-msvc/release/hwatch.exe", dir .. "/bin/hwatch.exe")
        os.tryrm(dir .. "/target")
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"), "hwatch: missing vcruntime dependency")
        os.cp(crt .. "/bin/vcruntime140.dll", dir .. "/bin/vcruntime140.dll")
    else
        -- The POSIX tarballs have bin/, man/ and completion/ at their root.
        local parent = archive:match("^(.*)/[^/]+$") or "."
        os.tryrm(dir)
        fs.mkdir_p(dir)
        for _, name in ipairs({"bin", "man", "completion"}) do
            os.mv(parent .. "/" .. name, dir .. "/" .. name)
        end
    end
    payload.require(required_files())
    return true
end

function config()
    xvm.add("hwatch", { bindir = pkginfo.install_dir() .. "/bin" })
    return true
end

function uninstall()
    xvm.remove("hwatch")
    return true
end
