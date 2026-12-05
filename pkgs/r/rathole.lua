-- Official rathole-org/rathole v0.5.0 assets (rapiz1/rathole redirects here).
-- SHA256s are from downloaded official ZIPs: upstream has no checksum/signature
-- assets or GitHub asset digests. All four ZIPs contain only rathole[.exe].
-- Both Linux binaries are UPX-packed; unpack before automatic ELF relocation.
-- The unpacked x86_64 binary needs OpenSSL 3, libgcc_s and glibc >= 2.34;
-- aarch64 is static and upstream's embedded build omits TLS/WebSocket features.
-- macOS Intel uses only Apple system libraries; no macOS ARM64 asset exists.
-- Windows imports VCRUNTIME140.dll, supplied app-locally from xim:vcruntime.
-- No service, firewall rule, shell integration or user configuration is created.
package = {
    spec = "2",
    name = "rathole",
    description = "Secure, lightweight reverse proxy for NAT traversal",
    homepage = "https://github.com/rathole-org/rathole",
    authors = {"rathole contributors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/rathole-org/rathole",
    docs = "https://github.com/rathole-org/rathole#quickstart",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "network"},
    keywords = {"rathole", "proxy", "nat", "tunnel"},
    programs = {"rathole"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/rathole-org/rathole/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/rathole-org/rathole/releases/download/${tag}/rathole-x86_64-unknown-linux-gnu.zip",
                        aarch64 = "https://github.com/rathole-org/rathole/releases/download/${tag}/rathole-aarch64-unknown-linux-musl.zip",
                    },
                    macosx = {
                        x86_64 = "https://github.com/rathole-org/rathole/releases/download/${tag}/rathole-x86_64-apple-darwin.zip",
                    },
                    windows = {
                        x86_64 = "https://github.com/rathole-org/rathole/releases/download/${tag}/rathole-x86_64-pc-windows-msvc.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            deps = {
                build = {"xim:upx@5.3.1"},
                runtime = {"xim:glibc@>=2.39", "xim:openssl@3.1.5", "xim:gcc-runtime@15.1.0"},
            },
            ["latest"] = { ref = "0.5.0" },
            ["0.5.0"] = {
                x86_64 = {
                    url = "https://github.com/rathole-org/rathole/releases/download/v0.5.0/rathole-x86_64-unknown-linux-gnu.zip",
                    sha256 = "3e7d0d0f365120cd3cd351d147d1a12ee960c8068b464d4dd533a3821873b80e",
                },
                aarch64 = {
                    url = "https://github.com/rathole-org/rathole/releases/download/v0.5.0/rathole-aarch64-unknown-linux-musl.zip",
                    sha256 = "fa4a6fc63d86f8f1faa7c103a845e4715ce79a048455c0eec897b27237576564",
                },
            },
        },
        macosx = {
            source = "https://github.com/rathole-org/rathole/releases/download/v${version}/rathole-${arch}-apple-darwin.zip",
            ["latest"] = { ref = "0.5.0" },
            ["0.5.0"] = { sha256 = {
                x86_64 = "768789bf3298d6ebcd03995ad1a0af4de83af5d894030c67e70edc229f61bd75",
            } },
        },
        windows = {
            deps = { runtime = {"xim:vcruntime"} },
            source = "https://github.com/rathole-org/rathole/releases/download/v${version}/rathole-${arch}-pc-windows-msvc.zip",
            ["latest"] = { ref = "0.5.0" },
            ["0.5.0"] = { sha256 = {
                x86_64 = "2f3b4900a63d32a14e1578b2de68f78daad89b7c47b9388c26d922962faef430",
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
    if os.getenv("OS") ~= "Windows_NT" then return {"rathole"} end
    -- The runtime provider owns the file set; do not maintain a second DLL list.
    local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                       "rathole: xim:vcruntime payload is missing")
    local dlls = fs.files(crt .. "/bin")
    assert(#dlls > 0, "rathole: xim:vcruntime has no runtime files")
    local files = {"rathole.exe"}
    for _, dll in ipairs(dlls) do
        files[#files + 1] = dll:gsub("\\", "/"):match("([^/]+)$")
    end
    return files, crt
end

function installed()
    local dir = pkginfo.install_dir()
    if not os.isfile(dir .. "/rathole") and not os.isfile(dir .. "/rathole.exe") then
        return false
    end
    local files = required_files()
    if not payload.present(files) then return false end
    local f = io.open(pkginfo.install_dir() .. "/" .. files[1], "rb")
    if not f then return false end
    local header = f:read(512) or ""
    f:close()
    -- Failed/partial unpacking must not turn the original wrapper into success.
    return not (header:sub(1, 4) == "\127ELF" and header:find("UPX!", 1, true))
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local dir = pkginfo.install_dir()
    local files, crt = required_files()
    if os.getenv("OS") == "Windows_NT" then
        payload.unpack()
        for i = 2, #files do
            os.cp(crt .. "/bin/" .. files[i], dir .. "/" .. files[i])
        end
    else
        local parent = archive:match("^(.*)/[^/]+$") or "."
        os.tryrm(dir)
        fs.mkdir_p(dir)
        os.mv(parent .. "/rathole", dir .. "/rathole")
        payload.require(files)
        shell.exec{"chmod", "+x", dir .. "/rathole"}
        if archive:find("linux", 1, true) then
            local upx = assert(pkginfo.build_dep("upx"),
                               "rathole: xim:upx payload is missing")
            shell.exec{upx.path .. "/upx", "-d", dir .. "/rathole"}
        end
    end
    payload.require(files)
    if not installed() then error("rathole: executable is missing or still UPX-packed") end
    return true
end

function config()
    xvm.add("rathole", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("rathole")
    return true
end
