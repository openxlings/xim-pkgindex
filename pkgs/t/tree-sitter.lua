-- tree-sitter: incremental parsing tools and grammar CLI.
--
-- Verified against tree-sitter/tree-sitter v0.27.2. Every digest below is the
-- GitHub release asset digest and matches a locally downloaded ZIP. Each ZIP is
-- flat and contains only `tree-sitter` (or `tree-sitter.exe` on Windows).
--
-- Linux binaries are dynamically linked to glibc/libgcc (the maximum required
-- GLIBC symbol is 2.39), so the Linux runtime closure is declared explicitly.
-- macOS binaries use only system frameworks and libraries. Windows x86_64
-- imports Microsoft's CRT; the app-local copy comes from xim:vcruntime. The
-- upstream Windows ARM64 binary is omitted because that provider currently has
-- no ARM64 payload. `cargo`, Node.js, and grammars are optional to the installed
-- CLI: the native QuickJS generator and config/help/version commands work
-- offline without downloading a grammar or invoking Node.
package = {
    spec = "2",

    name = "tree-sitter",
    description = "Parser generator and incremental parsing CLI",
    homepage = "https://tree-sitter.github.io/tree-sitter/",
    authors = {"Max Brunsfeld", "Tree-sitter contributors"},
    maintainers = {"Tree-sitter contributors"},
    licenses = {"MIT"},
    repo = "https://github.com/tree-sitter/tree-sitter",
    docs = "https://tree-sitter.github.io/tree-sitter/cli/",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "development", "parser", "tools"},
    keywords = {"tree-sitter", "parser", "grammar", "syntax", "incremental"},

    programs = {"tree-sitter"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/tree-sitter/tree-sitter/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/tree-sitter/tree-sitter/releases/download/${tag}/tree-sitter-cli-linux-x64.zip",
                            aarch64 = "https://github.com/tree-sitter/tree-sitter/releases/download/${tag}/tree-sitter-cli-linux-arm64.zip",
                        },
                        macosx = {
                            x86_64 = "https://github.com/tree-sitter/tree-sitter/releases/download/${tag}/tree-sitter-cli-macos-x64.zip",
                            aarch64 = "https://github.com/tree-sitter/tree-sitter/releases/download/${tag}/tree-sitter-cli-macos-arm64.zip",
                        },
                        windows = {
                            x86_64 = "https://github.com/tree-sitter/tree-sitter/releases/download/${tag}/tree-sitter-cli-windows-x64.zip",
                        },
                    },
                    required = true,
                },
            },
        },
    },

    xpm = {
        linux = {
            deps = { runtime = {"xim:glibc@>=2.39", "xim:gcc-runtime@15.1.0"} },
            source = {
                GLOBAL = "https://github.com/tree-sitter/tree-sitter/releases/download/v${version}/tree-sitter-cli-linux-${arch_alias}.zip",
            },
            ["latest"] = { ref = "0.27.2" },
            ["0.27.2"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "b4233ecc4f0e648d6d8ccc4bac96c00c712ca1a5eb1e0ca7197d29b750bffa6d",
                    aarch64 = "4598875d129dfef384b3d78da329b766f151c2f827404fb5f3363a135935d0d3",
                },
                revision = 1,
            },
        },
        macosx = {
            source = {
                GLOBAL = "https://github.com/tree-sitter/tree-sitter/releases/download/v${version}/tree-sitter-cli-macos-${arch_alias}.zip",
            },
            ["latest"] = { ref = "0.27.2" },
            ["0.27.2"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "7a44003e536a9074fca2693d83af4d6e9a746b47049f9a6971e3bd91d55e2313",
                    aarch64 = "2f5645377a5f99ce0b019a316a9a2f17457a53d6f494eff437433db69b6fc363",
                },
                revision = 1,
            },
        },
        windows = {
            deps = { runtime = {"xim:vcruntime"} },
            source = {
                GLOBAL = "https://github.com/tree-sitter/tree-sitter/releases/download/v${version}/tree-sitter-cli-windows-${arch_alias}.zip",
            },
            ["latest"] = { ref = "0.27.2" },
            ["0.27.2"] = {
                arch_alias = { x86_64 = "x64" },
                sha256 = {
                    x86_64 = "9a6dc00c08ed26e98c05481f08c6f83c5ff05c6756442aec2aff1800732ad3da",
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
import("xim.pkgindex.shell")

local function is_windows()
    if os.getenv("OS") == "Windows_NT" then return true end
    local dir = tostring(pkginfo.install_dir() or "")
    if dir:match("^[A-Za-z]:") or dir:find("\\", 1, true) then return true end
    return tostring(pkginfo.install_file() or ""):match("windows") ~= nil
end

-- Windows runtime files are enumerated from the provider rather than copied by
-- name, keeping the consumer in lockstep with the provider's verified payload.
local function required_files()
    local executable = is_windows() and "tree-sitter.exe" or "tree-sitter"
    if not is_windows() then return {executable} end

    assert(type(pkginfo.dep_install_dir) == "function",
           "tree-sitter: runtime dependency lookup is unavailable")
    local runtime_dir = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                               "tree-sitter: xim:vcruntime payload directory is missing")
    local runtime_files = fs.files(runtime_dir .. "/bin") or {}
    assert(#runtime_files > 0, "tree-sitter: vcruntime file inventory is empty")

    local files = {executable}
    for _, source in ipairs(runtime_files) do
        assert(os.isfile(source), "tree-sitter: runtime provider file is missing: " .. source)
        local name = source:gsub("\\", "/"):match("([^/]+)$")
        assert(name and name ~= "", "tree-sitter: invalid runtime provider path: " .. source)
        files[#files + 1] = name
    end
    return files, runtime_files
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then error("tree-sitter: install_file is empty") end

    local normalized = archive:gsub("\\", "/")
    local parent = normalized:match("^(.*)/[^/]+$") or "."
    local executable = is_windows() and "tree-sitter.exe" or "tree-sitter"
    local dir = pkginfo.install_dir()
    local files, runtime_files = required_files()

    os.tryrm(dir)
    fs.mkdir_p(dir)
    if os.isfile(archive) then
        if is_windows() then
            payload.unpack{}
        else
            shell.exec({"unzip", "-q", "-o", archive, "-d", dir})
        end
    elseif os.isfile(parent .. "/" .. executable) then
        os.mv(parent .. "/" .. executable, dir .. "/" .. executable)
    else
        error("tree-sitter: neither archive (" .. archive .. ") nor extracted binary exists")
    end

    if is_windows() then
        for _, source in ipairs(runtime_files or {}) do
            os.cp(source, dir)
        end
    else
        shell.exec({"chmod", "+x", dir .. "/" .. executable})
    end

    return payload.require(files)
end

function config()
    xvm.add("tree-sitter", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("tree-sitter")
    return true
end
