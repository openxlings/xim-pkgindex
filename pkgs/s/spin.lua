-- Official Spin CLI archives only; plugins and templates remain user-managed.
package = {
    spec = "2",
    name = "spin",
    description = "CLI for building and running WebAssembly applications with Spin",
    homepage = "https://spinframework.dev",
    repo = "https://github.com/spinframework/spin",
    docs = "https://spinframework.dev/docs",
    authors = {"Spin Framework contributors"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"development", "tools"},
    keywords = {"spin", "webassembly", "wasm", "wasi"},
    programs = {"spin"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/spinframework/spin/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/spinframework/spin/releases/download/v${version}/spin-v${version}-static-linux-amd64.tar.gz",
                        aarch64 = "https://github.com/spinframework/spin/releases/download/v${version}/spin-v${version}-static-linux-aarch64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/spinframework/spin/releases/download/v${version}/spin-v${version}-macos-amd64.tar.gz",
                        aarch64 = "https://github.com/spinframework/spin/releases/download/v${version}/spin-v${version}-macos-aarch64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/spinframework/spin/releases/download/v${version}/spin-v${version}-windows-amd64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/spinframework/spin/releases/download/v${version}/spin-v${version}-static-linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "4.3.0" },
            ["4.3.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "aarch64" },
                sha256 = {
                    x86_64 = "25de087b1f8443e979c8de1339e412c882dcb19eb5990c7888f9d206d0fbfa44",
                    aarch64 = "bd2205a74f70bada243839e7bdf06f55b572b19e6f799d5369d6c4071802bc94",
                },
            },
        },
        macosx = {
            source = "https://github.com/spinframework/spin/releases/download/v${version}/spin-v${version}-macos-${arch_alias}.tar.gz",
            ["latest"] = { ref = "4.3.0" },
            ["4.3.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "aarch64" },
                sha256 = {
                    x86_64 = "424d86ba45ab24afc4cc075490c8ceee699d1c5d4fc153eb13686b8039a3846d",
                    aarch64 = "8ce0a759dca9756d7651f873eaba7d2bb1e0ce5ab34ea10efe5cacdd41175fed",
                },
            },
        },
        windows = {
            source = "https://github.com/spinframework/spin/releases/download/v${version}/spin-v${version}-windows-${arch_alias}.zip",
            ["latest"] = { ref = "4.3.0" },
            ["4.3.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "025238e55332cb02da0b4836ee0a6447e1d312d00fe27530455983dd5e4a8db1",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files(exe)
    return { exe, "LICENSE", "README.md", "crt.pem", "spin.sig" }
end

function installed()
    return payload.present(required_files("spin"))
        or payload.present(required_files("spin.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    if archive:match("%.zip$") then
        payload.unpack{}
        payload.require(required_files("spin.exe"))
    else
        local parent = archive:match("^(.*)/[^/]+$") or "."
        local dir = pkginfo.install_dir()
        fs.mkdir_p(dir)
        for _, file in ipairs(required_files("spin")) do
            os.mv(parent .. "/" .. file, dir .. "/" .. file)
        end
        payload.require(required_files("spin"))
    end
    return true
end

function config()
    xvm.add("spin", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("spin")
    return true
end
