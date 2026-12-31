-- wasmtime: the WebAssembly runtime of the Bytecode Alliance, and the runner of
-- this index's `wasm` programs (docs/16-wasm-programs.md).
--
-- Upstream's archives, each with one top-level directory that holds `wasmtime`
-- (or `wasmtime.exe`), LICENSE and README.md:
--   * linux:   the glibc build (symbols up to GLIBC_2.28, and libgcc_s.so.1).
--              Upstream's `-musl` build is linked dynamically too and needs a
--              musl loader at /lib.
--   * macosx:  links the system's libraries alone.
--   * windows: imports the system's DLLs alone, no VCRUNTIME.
package = {
    spec = "2",

    name = "wasmtime",
    description = "A fast and secure runtime for WebAssembly; runs this index's wasm programs",
    homepage = "https://wasmtime.dev",
    authors = {"Bytecode Alliance"},
    maintainers = {"https://github.com/bytecodealliance/wasmtime/graphs/contributors"},
    licenses = {"Apache-2.0 WITH LLVM-exception"},
    repo = "https://github.com/bytecodealliance/wasmtime",
    docs = "https://docs.wasmtime.dev",
    ci = { mirror = true },

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"runtime", "wasm", "cli"},
    keywords = {"wasm", "wasi", "webassembly", "runtime", "runner"},

    programs = {"wasmtime"},
    xvm_enable = true,

    -- A program of format `wasm` gets its name, its arguments, the environment
    -- and the network as any program does. Of the files it reaches the
    -- directory it is started in and what is beneath it: a WASI program has one
    -- root for its relative and its absolute names, so it cannot have the
    -- machine's root beside it.
    runs = {
        wasm = {
            program = "wasmtime",
            command = {
                "${program}", "run", "--argv0=${argv0}", "--dir=.",
                "-Sinherit-env=y,inherit-network=y,allow-ip-name-lookup=y", "${file}",
            },
        },
    },

    extensions = {
        autoupdate = {
            source = "https://github.com/bytecodealliance/wasmtime/releases",
            tag = "v${version}",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/bytecodealliance/wasmtime/releases/download/${tag}/wasmtime-v${version}-x86_64-linux.tar.xz",
                            aarch64 = "https://github.com/bytecodealliance/wasmtime/releases/download/${tag}/wasmtime-v${version}-aarch64-linux.tar.xz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/bytecodealliance/wasmtime/releases/download/${tag}/wasmtime-v${version}-x86_64-macos.tar.xz",
                            aarch64 = "https://github.com/bytecodealliance/wasmtime/releases/download/${tag}/wasmtime-v${version}-aarch64-macos.tar.xz",
                        },
                        windows = {
                            x86_64 = "https://github.com/bytecodealliance/wasmtime/releases/download/${tag}/wasmtime-v${version}-x86_64-windows.zip",
                            aarch64 = "https://github.com/bytecodealliance/wasmtime/releases/download/${tag}/wasmtime-v${version}-aarch64-windows.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/bytecodealliance/wasmtime/releases/download/v${version}/wasmtime-v${version}-${arch}-linux.tar.xz",
            deps = { runtime = { "xim:glibc", "xim:gcc-runtime" } },
            ["latest"] = { ref = "52.0.1" },
            ["52.0.1"] = {
                sha256 = {
                    x86_64 = "d9ba28a44c5eef07c6ca9290264433087895a601aef48ba7ea37d92922fdca9b",
                    aarch64 = "58149ae79333e859908004dfeeac34648bf47b69a82e255a7971693365f829ca",
                },
            },
        },
        macosx = {
            source = "https://github.com/bytecodealliance/wasmtime/releases/download/v${version}/wasmtime-v${version}-${arch}-macos.tar.xz",
            ["latest"] = { ref = "52.0.1" },
            ["52.0.1"] = {
                sha256 = {
                    x86_64 = "cbd8df41601b1a0dd9cd38909b53e70fb00b4fcacbd93bb1308d4f00643dac1f",
                    aarch64 = "3b4db97627b6f58737f9fda994a861a49a38044382eaf357625233361fa57ef3",
                },
            },
        },
        windows = {
            source = "https://github.com/bytecodealliance/wasmtime/releases/download/v${version}/wasmtime-v${version}-${arch}-windows.zip",
            ["latest"] = { ref = "52.0.1" },
            ["52.0.1"] = {
                sha256 = {
                    x86_64 = "7dd398f6c5347d5f0b421fb13c3805ee0e1c08198d2fc499cdcedb539bb986c6",
                    aarch64 = "2a31607a3a91fb50c6a3d33b1a0307d1c1a4dee03ecc6f943914e08db0d05c0e",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function program()
    return pkginfo.platform() == "windows" and "wasmtime.exe" or "wasmtime"
end

function installed()
    return payload.present({ program() })
end

function install()
    local stem = path.filename(pkginfo.install_file()):gsub("%.tar%.xz$", ""):gsub("%.zip$", "")
    payload.unpack{ extracted = stem, strip = 1 }
    payload.require({ program(), "LICENSE" })
    return true
end

function config()
    xvm.add("wasmtime", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("wasmtime")
    return true
end
