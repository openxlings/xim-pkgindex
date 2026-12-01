-- Official v0.9.4 archives contain only mcfly[.exe] at their root.
-- Linux musl binaries are static; Windows imports VCRUNTIME140.dll, staged
-- beside the executable from xim:vcruntime. Upstream publishes no macOS ARM64
-- build, and the macOS CI runner is arm64, so macosx is not declared here.
-- Shell integration is opt-in: users evaluate `mcfly init <shell>` themselves.
package = {
    spec = "2",
    name = "mcfly",
    description = "Fly through your shell history with an intelligent search engine",
    homepage = "https://github.com/cantino/mcfly",
    repo = "https://github.com/cantino/mcfly",
    docs = "https://github.com/cantino/mcfly#usage",
    authors = {"Andrew Cantino"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "tools"},
    keywords = {"mcfly", "history", "shell", "search", "rust"},
    programs = {"mcfly"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/cantino/mcfly/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/cantino/mcfly/releases/download/${tag}/mcfly-${tag}-x86_64-unknown-linux-musl.tar.gz",
                        aarch64 = "https://github.com/cantino/mcfly/releases/download/${tag}/mcfly-${tag}-aarch64-unknown-linux-musl.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/cantino/mcfly/releases/download/${tag}/mcfly-${tag}-x86_64-pc-windows-msvc.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/mcfly
                GLOBAL = "https://github.com/cantino/mcfly/releases/download/v${version}/mcfly-v${version}-${arch}-unknown-linux-musl.tar.gz",
                CN = "https://gitcode.com/xlings-res/mcfly/releases/download/${version}/mcfly-v${version}-${arch}-unknown-linux-musl.tar.gz",
            },
            ["latest"] = { ref = "0.9.4" },
            ["0.9.4"] = {
                sha256 = {
                    x86_64 = "72d2c6fdaa111ac96c2cf725fc40e313e2856643482be58608911a09440313f1",
                    aarch64 = "57eb23c3c40b3a7675dc1fe3b785501a6a41598b9b3cbe35d80f8d65267cf1cd",
                },
                revision = 1,
            },
        },
        -- Upstream publishes no macOS ARM64 build (x86_64-apple-darwin only);
        -- the macOS CI runner is arm64, so an x86_64-only macosx platform
        -- fails fail-closed there. Omit macosx until upstream ships an ARM build.
        windows = {
            deps = { runtime = { "xim:vcruntime" } },
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/mcfly
                GLOBAL = "https://github.com/cantino/mcfly/releases/download/v${version}/mcfly-v${version}-${arch}-pc-windows-msvc.zip",
                CN = "https://gitcode.com/xlings-res/mcfly/releases/download/${version}/mcfly-v${version}-${arch}-pc-windows-msvc.zip",
            },
            ["latest"] = { ref = "0.9.4" },
            ["0.9.4"] = {
                sha256 = {
                    x86_64 = "a390a094a8dfc324f4e474f8d8eb4eed956386170242adba3eadbe3a298f8193",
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
    return os.getenv("OS") == "Windows_NT"
        or tostring(pkginfo.install_dir()):match("^[A-Za-z]:") ~= nil
end

local function required_files()
    if not is_windows() then return { "mcfly" } end
    local crt = pkginfo.dep_install_dir and pkginfo.dep_install_dir("xim:vcruntime")
    if not crt then return nil end
    local files = { "mcfly.exe" }
    for _, file in ipairs(fs.files(crt .. "/bin") or {}) do
        if file:lower():match("%.dll$") then
            files[#files + 1] = file:gsub("\\", "/"):match("([^/]+)$")
        end
    end
    if #files == 1 then return nil end
    return files, crt
end

function installed()
    local files = required_files()
    return files ~= nil and payload.present(files)
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    local dir = pkginfo.install_dir()
    local files, crt = required_files()
    if not files then error("mcfly: xim:vcruntime DLL payload is missing") end
    if is_windows() then
        payload.unpack{}
        -- Copy the dependency's runtime set without pinning a toolset's filenames.
        for i = 2, #files do
            local dll = crt .. "/bin/" .. files[i]
            if not os.isfile(dll) then error("mcfly: missing " .. dll) end
            os.cp(dll, dir .. "/" .. files[i])
        end
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        if os.isfile(archive) then
            shell.exec({ "tar", "-xzf", archive, "-C", dir })
        else
            -- Some clients remove the archive after pre-extracting flat payloads.
            local parent = archive:gsub("\\", "/"):match("^(.*)/[^/]+$") or "."
            local exe = parent .. "/mcfly"
            if not os.isfile(exe) then error("mcfly: missing " .. exe) end
            os.mv(exe, dir .. "/mcfly")
        end
        shell.exec({ "chmod", "+x", dir .. "/mcfly" })
    end
    return payload.require(files)
end

function config()
    xvm.add("mcfly", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("mcfly")
    return true
end
