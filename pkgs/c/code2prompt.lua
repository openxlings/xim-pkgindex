package = {
    spec = "2",

    name = "code2prompt",
    description = "Convert codebases into prompts for large language models",
    homepage = "https://code2prompt.dev",
    authors = {"mufeedvh"},
    maintainers = {"mufeedvh"},
    licenses = {"MIT"},
    repo = "https://github.com/mufeedvh/code2prompt",
    docs = "https://code2prompt.dev/docs/welcome/",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"ai", "cli", "developer-tools", "tools"},
    keywords = {"code2prompt", "llm", "prompt", "codebase", "context"},

    programs = {"code2prompt"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/mufeedvh/code2prompt/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/mufeedvh/code2prompt/releases/download/${tag}/code2prompt-x86_64-unknown-linux-gnu",
                        },
                        macosx = {
                            aarch64 = "https://github.com/mufeedvh/code2prompt/releases/download/${tag}/code2prompt-aarch64-apple-darwin",
                            x86_64 = "https://github.com/mufeedvh/code2prompt/releases/download/${tag}/code2prompt-x86_64-apple-darwin",
                        },
                        windows = {
                            x86_64 = "https://github.com/mufeedvh/code2prompt/releases/download/${tag}/code2prompt-x86_64-pc-windows-msvc.exe",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            deps = {
                runtime = { "xim:glibc@>=2.39", "xim:gcc-runtime@15.1.0", "xim:zlib" },
            },
            ["latest"] = { ref = "4.2.0" },
            ["4.2.0"] = {
                x86_64 = {
                    url = "https://github.com/mufeedvh/code2prompt/releases/download/v4.2.0/code2prompt-x86_64-unknown-linux-gnu",
                    sha256 = "69ff91f6e690de4814f38eb79d1fff5971d5a39bdc82b23ea784dcd450bf965f",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "4.2.0" },
            ["4.2.0"] = {
                aarch64 = {
                    url = "https://github.com/mufeedvh/code2prompt/releases/download/v4.2.0/code2prompt-aarch64-apple-darwin",
                    sha256 = "23e78b3fca75c898e52b128276e8959e7f9524e7b9aced59521868c38b78e596",
                },
                x86_64 = {
                    url = "https://github.com/mufeedvh/code2prompt/releases/download/v4.2.0/code2prompt-x86_64-apple-darwin",
                    sha256 = "97f588d80f6bf39ad65b1440bc1c8e8ed125a276f87e3f08c0a62564d56dda57",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "4.2.0" },
            ["4.2.0"] = {
                x86_64 = {
                    url = "https://github.com/mufeedvh/code2prompt/releases/download/v4.2.0/code2prompt-x86_64-pc-windows-msvc.exe",
                    sha256 = "e3285c8b7319659c9e6fda4b63a1cb5d83e07b1688df83ed224fdb801d9da7d1",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")

local function _target_for(source, dir)
    local name = tostring(source):lower():match("%.exe$") and "code2prompt.exe" or "code2prompt"
    return dir .. "/" .. name
end

function installed()
    local dir = pkginfo.install_dir()
    return os.isfile(dir .. "/code2prompt") or os.isfile(dir .. "/code2prompt.exe")
end

function install()
    local source = pkginfo.install_file()
    if not source or not os.isfile(source) then
        error("code2prompt: downloaded executable is missing")
    end

    local dir = pkginfo.install_dir()
    local target = _target_for(source, dir)

    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(source, target)

    if target:match("%.exe$") == nil then
        system.exec(string.format([[chmod +x "%s"]], target))
    end

    if not os.isfile(target) then
        error("code2prompt: executable missing after install at " .. target)
    end
    return true
end

function config()
    xvm.add("code2prompt", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("code2prompt")
    return true
end
