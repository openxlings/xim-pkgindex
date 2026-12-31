-- Official flat archives contain both ghz and ghz-web plus LICENSE.
-- Hashes verified against upstream .sha256 sidecars and GitHub asset digests.
package = {
    spec = "2",
    name = "ghz",
    description = "Command-line gRPC benchmarking and load testing with a web companion",
    homepage = "https://ghz.sh/",
    repo = "https://github.com/bojand/ghz",
    docs = "https://ghz.sh/docs/intro",
    authors = { "bojand" },
    licenses = { "Apache-2.0" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "network" },
    keywords = { "grpc", "benchmark", "load-testing" },
    -- What is there on every system; ghz-web is registered where upstream's archive has it (has_web).
    programs = { "ghz" },
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/bojand/ghz/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/bojand/ghz/releases/download/${tag}/ghz-linux-x86_64.tar.gz",
                        aarch64 = "https://github.com/bojand/ghz/releases/download/${tag}/ghz-linux-arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/bojand/ghz/releases/download/${tag}/ghz-darwin-x86_64.tar.gz",
                        aarch64 = "https://github.com/bojand/ghz/releases/download/${tag}/ghz-darwin-arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/bojand/ghz/releases/download/${tag}/ghz-windows-x86_64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/bojand/ghz/releases/download/v${version}/ghz-linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.121.0" },
            ["0.121.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "9ae3b93f2c46dac9136e29e81b4a1de8d4e56f092a6fe46884a25c9c83cb2324",
                    aarch64 = "02a40abcfc10b98eab5b693511abe044f5a3410d77bcc86c9a3a0eeb615eb77a",
                },
            },
        },
        macosx = {
            source = "https://github.com/bojand/ghz/releases/download/v${version}/ghz-darwin-${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.121.0" },
            ["0.121.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "a8434978e47f476d75c70244bd78e22e5db56dcb38bb3f9ba5a0b52a9c7ed78a",
                    aarch64 = "7fb423cacf60f581b0f0f88f9360e1ad73af514251cf3b32ca2b9d390a7bfb94",
                },
            },
        },
        windows = {
            source = "https://github.com/bojand/ghz/releases/download/v${version}/ghz-windows-x86_64.zip",
            ["latest"] = { ref = "0.121.0" },
            ["0.121.0"] = {
                sha256 = {
                    x86_64 = "80329e20b6fe6ccf1cda7c6fe454b2611d12298d6056d067f2229b57d8b151ca",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

-- Upstream's Linux ARM64 archive has ghz for ARM64 and ghz-web for x86_64 (0.121.0): there the package is ghz alone.
local function has_web()
    return not (pkginfo.platform() == "linux" and pkginfo.arch() == "aarch64")
end

local function required_files(suffix)
    local files = { "ghz" .. suffix, "LICENSE" }
    if has_web() then table.insert(files, "ghz-web" .. suffix) end
    return files
end

function installed()
    return payload.present(required_files(""))
        or payload.present(required_files(".exe"))
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    local windows = archive:match("%.zip$") ~= nil
    if windows then
        payload.unpack{}
    else
        -- The tarballs are flat: extract only this archive, not the cache directory.
        os.tryrm(dir)
        fs.mkdir_p(dir)
        fs.extract(archive, dir)
    end
    if not has_web() then fs.remove(dir .. "/ghz-web") end
    payload.require(required_files(windows and ".exe" or ""))
    return true
end

function config()
    xvm.add("ghz", { bindir = pkginfo.install_dir() })
    if has_web() then xvm.add("ghz-web", { bindir = pkginfo.install_dir() }) end
    return true
end

function uninstall()
    xvm.remove("ghz")
    if has_web() then xvm.remove("ghz-web") end
    return true
end
