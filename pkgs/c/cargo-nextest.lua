-- cargo-nextest: a Rust test runner that integrates as Cargo's `nextest` subcommand.
--
-- Official cargo-nextest-0.9.152 release assets and SHA-256 sidecars were checked:
--   linux/x86_64    cargo-nextest-0.9.152-x86_64-unknown-linux-musl.tar.gz
--   linux/aarch64   cargo-nextest-0.9.152-aarch64-unknown-linux-musl.tar.gz
--   macOS both      cargo-nextest-0.9.152-universal-apple-darwin.tar.gz
--   Windows x86_64  cargo-nextest-0.9.152-x86_64-pc-windows-msvc.zip
-- Windows ARM64 is omitted: its PE imports the MSVC runtime, but the index's
-- runtime provider currently supports only x86_64. Windows x86_64 declares
-- xim:vcruntime and copies the provider's runtime files app-local. The macOS
-- universal executable imports only /usr/lib and /System/Library libraries,
-- not Homebrew paths. The binary itself runs without Rust; `cargo nextest`
-- needs Cargo, and running Rust project tests additionally needs Rust.

package = {
    spec = "2",

    name = "cargo-nextest",
    description = "A fast Cargo subcommand for running Rust tests",
    homepage = "https://nexte.st/",
    authors = {"nextest-rs contributors"},
    maintainers = {"nextest-rs"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/nextest-rs/nextest",
    docs = "https://nexte.st/docs/",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"testing", "rust", "cli", "tools"},
    keywords = {"cargo-nextest", "nextest", "cargo", "rust", "test", "runner"},

    programs = {"cargo-nextest"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/nextest-rs/nextest/releases",
            tag = "cargo-nextest-${version}",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/nextest-rs/nextest/releases/download/${tag}/cargo-nextest-${version}-x86_64-unknown-linux-musl.tar.gz",
                            aarch64 = "https://github.com/nextest-rs/nextest/releases/download/${tag}/cargo-nextest-${version}-aarch64-unknown-linux-musl.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/nextest-rs/nextest/releases/download/${tag}/cargo-nextest-${version}-universal-apple-darwin.tar.gz",
                            aarch64 = "https://github.com/nextest-rs/nextest/releases/download/${tag}/cargo-nextest-${version}-universal-apple-darwin.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/nextest-rs/nextest/releases/download/${tag}/cargo-nextest-${version}-x86_64-pc-windows-msvc.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/nextest-rs/nextest/releases/download/cargo-nextest-${version}/cargo-nextest-${version}-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "0.9.152" },
            ["0.9.152"] = {
                sha256 = {
                    x86_64 = "521c5f790ed07ee69d0a88403d9d86a8c8ab27977f12fc73f22aa4e7e14a0f71",
                    aarch64 = "f168dbfe9c9c3a4b247cf10d9c260f3dac90a1373f5c4b1bfd3b0b8ac8d77095",
                },
            },
        },
        macosx = {
            source = "https://github.com/nextest-rs/nextest/releases/download/cargo-nextest-${version}/cargo-nextest-${version}-universal-apple-darwin.tar.gz",
            ["latest"] = { ref = "0.9.152" },
            ["0.9.152"] = {
                sha256 = {
                    x86_64 = "2fadf57df4243e691f088ee3bff4f4ab9af16da0c95a1db84b5cb1685e098a76",
                    aarch64 = "2fadf57df4243e691f088ee3bff4f4ab9af16da0c95a1db84b5cb1685e098a76",
                },
            },
        },
        windows = {
            deps = { runtime = { "xim:vcruntime" } },
            source = "https://github.com/nextest-rs/nextest/releases/download/cargo-nextest-${version}/cargo-nextest-${version}-${arch}-pc-windows-msvc.zip",
            ["latest"] = { ref = "0.9.152" },
            ["0.9.152"] = {
                sha256 = {
                    x86_64 = "cc6bf4b6a7ac18e462cd6c9bae67e26921b888249c2988c6acabf3df387ed9d6",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

function installed()
    return payload.present({"cargo-nextest"})
        or payload.present({"cargo-nextest.exe"})
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then
        error("cargo-nextest: install_file is empty")
    end

    local dir = pkginfo.install_dir()
    local normalized = archive:gsub("\\", "/")
    local is_windows = normalized:match("%.zip$") ~= nil

    os.tryrm(dir)
    fs.mkdir_p(dir)
    if is_windows then
        -- The upstream Windows zip is flat and contains cargo-nextest.exe.
        payload.unpack{}

        if not pkginfo.dep_install_dir then
            error("cargo-nextest: xim:vcruntime runtime dependency lookup is unavailable")
        end
        local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                           "cargo-nextest: xim:vcruntime payload directory is missing")
        local runtime_files = fs.files(crt .. "/bin") or {}
        if #runtime_files == 0 then
            error("cargo-nextest: xim:vcruntime/bin contains no runtime files")
        end
        for _, runtime_file in ipairs(runtime_files) do
            os.cp(runtime_file, dir)
        end
    else
        -- Linux and macOS release tarballs are flat single-binary archives.
        shell.exec({"tar", "-xzf", archive, "-C", dir})
        shell.exec({"chmod", "+x", dir .. "/cargo-nextest"})
    end

    payload.require(is_windows and {"cargo-nextest.exe"} or {"cargo-nextest"})
    return true
end

function config()
    -- Register only the Cargo plugin binary; do not replace or register `cargo`.
    xvm.add("cargo-nextest", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("cargo-nextest")
    return true
end
