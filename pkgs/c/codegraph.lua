-- CodeGraph: standalone local code intelligence CLI and semantic code graph.
--
-- v1.6.7 is the latest stable upstream release. The six official bundles and
-- SHA256SUMS were downloaded and compared independently. Each bundle preserves
-- its complete relative layout: launcher, bundled Node runtime, JS CLI, native
-- Rust kernel, WebAssembly parsers, and runtime dependencies. No Node/npm build
-- or global runtime is needed. This recipe only installs the CLI and registers
-- its shim; it never runs CodeGraph's agent installer, upgrade, or uninstaller.
--
-- Linux bundles use the host's glibc/libgcc: the kernel addon needs GLIBC_2.34.
-- This is a native ABI requirement of upstream's artifacts, not an added xpkg
-- dependency. No CN mirror has been verified, so resources use upstream GLOBAL.

package = {
    spec = "2",
    name = "codegraph",
    description = "Local semantic code intelligence and knowledge graph CLI",
    homepage = "https://getcodegraph.com",
    authors = {"Colby McHenry"},
    maintainers = {"Colby McHenry"},
    licenses = {"MIT"},
    repo = "https://github.com/colbymchenry/codegraph",
    docs = "https://colbymchenry.github.io/codegraph/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"development", "tools"},
    keywords = {"codegraph", "code intelligence", "knowledge graph", "semantic search", "mcp"},
    programs = {"codegraph"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/colbymchenry/codegraph/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/colbymchenry/codegraph/releases/download/${tag}/codegraph-linux-x64.tar.gz",
                            aarch64 = "https://github.com/colbymchenry/codegraph/releases/download/${tag}/codegraph-linux-arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/colbymchenry/codegraph/releases/download/${tag}/codegraph-darwin-x64.tar.gz",
                            aarch64 = "https://github.com/colbymchenry/codegraph/releases/download/${tag}/codegraph-darwin-arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/colbymchenry/codegraph/releases/download/${tag}/codegraph-win32-x64.zip",
                            aarch64 = "https://github.com/colbymchenry/codegraph/releases/download/${tag}/codegraph-win32-arm64.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/colbymchenry/codegraph/releases/download/v${version}/codegraph-linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.6.7" },
            ["1.6.7"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "55910bef8053997c5ffd0224e87d6543a498f0ad7ac320458fb33df662217a16",
                    aarch64 = "bc1628a1c1aed58db08976fcbf7f297c9a166b6a112c09ca08c588549c4e4dec",
                },
            },
        },
        macosx = {
            source = "https://github.com/colbymchenry/codegraph/releases/download/v${version}/codegraph-darwin-${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.6.7" },
            ["1.6.7"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "7948dfea4a74d63bfb68c700091de89dbd372e76c47ba9ce56fecb021afa430e",
                    aarch64 = "76ed0835ec605ee7c3542325c33af358e53f75db9280eae1eea6636f62f7542e",
                },
            },
        },
        windows = {
            source = "https://github.com/colbymchenry/codegraph/releases/download/v${version}/codegraph-win32-${arch_alias}.zip",
            ["latest"] = { ref = "1.6.7" },
            ["1.6.7"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "b2c7c9d71ecb7616103f50b9592e15cbc21877667d3c4f530a48ed354060ad2c",
                    aarch64 = "dedf14412c1c19827bbc75391c2f1f522410b9bab4596d2139c5a94b1f11e68f",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")
import("xim.pkgindex.winpath")

local ARCHIVE_ROOTS = {
    "codegraph-linux-x64",
    "codegraph-linux-arm64",
    "codegraph-darwin-x64",
    "codegraph-darwin-arm64",
    "codegraph-win32-x64",
    "codegraph-win32-arm64",
}

local function required_files(windows)
    local files = {
        windows and "bin/codegraph.cmd" or "bin/codegraph",
        windows and "node.exe" or "node",
        "lib/dist/bin/codegraph.js",
        "lib/kernel/codegraph-kernel.node",
        "lib/package.json",
        "lib/node_modules/@clack/prompts/package.json",
        "lib/node_modules/commander/package.json",
        "lib/node_modules/fast-string-width/package.json",
        "lib/node_modules/fast-wrap-ansi/package.json",
        "lib/node_modules/ignore/package.json",
        "lib/node_modules/jsonc-parser/package.json",
        "lib/node_modules/picomatch/package.json",
        "lib/node_modules/sisteransi/package.json",
        "lib/node_modules/tree-sitter-wasms/package.json",
        "lib/node_modules/tree-sitter-wasms/out/tree-sitter-typescript.wasm",
        "lib/node_modules/web-tree-sitter/package.json",
    }
    return files
end

function installed()
    local windows = os.isfile(pkginfo.install_dir() .. "/node.exe")
    return payload.present(required_files(windows))
end

function install()
    local archive = tostring(pkginfo.install_file() or ""):gsub("\\", "/")
    local windows = archive:match("%.zip$") ~= nil
    if archive == "" or (not windows and not archive:match("%.tar%.gz$")) then
        error("codegraph: expected an upstream .tar.gz or .zip bundle")
    end

    payload.unpack({ extracted = ARCHIVE_ROOTS, strip = windows and 1 or nil })
    if not windows then
        shell.exec({ "chmod", "+x", pkginfo.install_dir() .. "/bin/codegraph" })
    end
    payload.require(required_files(windows))
    return true
end

function config()
    local bindir = pkginfo.install_dir() .. "/bin"
    local options = { bindir = bindir }
    if os.isfile(pkginfo.install_dir() .. "/node.exe") then
        options.bindir = winpath.native(bindir)
        options.filename = "codegraph.cmd"
    end
    xvm.add("codegraph", options)
    return true
end

function uninstall()
    xvm.remove("codegraph")
    return true
end
