-- qjs-wasi: QuickJS-ng's JavaScript interpreter as one WebAssembly program, the
-- same file on every system and architecture. The reference of a package of
-- format `wasm` (docs/16-wasm-programs.md): xlings starts it with the package
-- that runs the format, wasmtime, and it reaches the files of the directory it
-- is started in alone.
package = {
    spec = "2",

    name = "qjs-wasi",
    description = "QuickJS-ng's JavaScript interpreter as a WebAssembly program: a script reaches the files of the current directory alone",
    homepage = "https://quickjs-ng.github.io/quickjs/",
    authors = {"Fabrice Bellard", "Charlie Gordon", "QuickJS-ng contributors"},
    maintainers = {"https://github.com/quickjs-ng/quickjs/graphs/contributors"},
    licenses = {"MIT"},
    repo = "https://github.com/quickjs-ng/quickjs",
    docs = "https://quickjs-ng.github.io/quickjs/cli",
    ci = { mirror = true },

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"javascript", "wasm", "cli"},
    keywords = {"javascript", "quickjs", "wasm", "wasi", "interpreter", "sandbox"},

    programs = {"qjs-wasi"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/quickjs-ng/quickjs/releases",
            tag = "v${version}",
            resources = {
                GLOBAL = {
                    required = true,
                    url = "https://github.com/quickjs-ng/quickjs/releases/download/${tag}/qjs-wasi.wasm",
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/quickjs-ng/quickjs/releases/download/v${version}/qjs-wasi.wasm",
            deps = { runtime = { "xim:wasmtime@>=52" } },
            ["latest"] = { ref = "0.19.0" },
            ["0.19.0"] = {
                sha256 = {
                    x86_64 = "bfc10fe54bea5428cc25c90284eefa06e91f48ec57c4c5c2407f838da61d4f22",
                    aarch64 = "bfc10fe54bea5428cc25c90284eefa06e91f48ec57c4c5c2407f838da61d4f22",
                },
            },
        },
        macosx = {
            source = "https://github.com/quickjs-ng/quickjs/releases/download/v${version}/qjs-wasi.wasm",
            deps = { runtime = { "xim:wasmtime@>=52" } },
            ["latest"] = { ref = "0.19.0" },
            ["0.19.0"] = {
                sha256 = {
                    x86_64 = "bfc10fe54bea5428cc25c90284eefa06e91f48ec57c4c5c2407f838da61d4f22",
                    aarch64 = "bfc10fe54bea5428cc25c90284eefa06e91f48ec57c4c5c2407f838da61d4f22",
                },
            },
        },
        windows = {
            source = "https://github.com/quickjs-ng/quickjs/releases/download/v${version}/qjs-wasi.wasm",
            deps = { runtime = { "xim:wasmtime@>=52" } },
            ["latest"] = { ref = "0.19.0" },
            ["0.19.0"] = {
                sha256 = {
                    x86_64 = "bfc10fe54bea5428cc25c90284eefa06e91f48ec57c4c5c2407f838da61d4f22",
                    aarch64 = "bfc10fe54bea5428cc25c90284eefa06e91f48ec57c4c5c2407f838da61d4f22",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local FILE = "qjs-wasi.wasm"

function installed()
    return payload.present({ FILE })
end

function install()
    fs.mkdir(pkginfo.install_dir())
    fs.copy(pkginfo.install_file(), path.join(pkginfo.install_dir(), FILE))
    payload.require({ FILE })
    return true
end

function config()
    xvm.add("qjs-wasi", { file = FILE, format = "wasm", runner = "xim:wasmtime@>=52" })
    return true
end

function uninstall()
    xvm.remove("qjs-wasi")
    return true
end
