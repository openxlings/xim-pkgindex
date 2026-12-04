-- Official bee-san/RustScan 2.4.1 release assets (the former RustScan/RustScan
-- repository redirects here). SHA256 values were computed from downloaded assets;
-- upstream publishes neither checksum sidecars nor GitHub asset digests.
-- Linux x86_64 is static-pie; aarch64 requires glibc and libgcc_s.
-- macOS imports only Apple system libraries. Windows needs app-local vcruntime.
-- POSIX x86_64/macOS ZIPs wrap a flat tar.gz; Linux aarch64/Windows ZIPs are flat.
-- Updates remain manual because the mixed, nested archive layouts need review.
-- No daemon, firewall rule, shell integration or configuration is installed.
-- Nmap is optional and not bundled: use --greppable or --scripts none for
-- standalone scanning, or install Nmap separately for its integration.
package = {
    spec = "2",
    name = "rustscan",
    description = "Fast TCP/UDP port scanner with optional Nmap integration",
    homepage = "https://github.com/bee-san/RustScan",
    authors = {"RustScan contributors"},
    maintainers = {"bee-san"},
    licenses = {"GPL-3.0-only"},
    repo = "https://github.com/bee-san/RustScan",
    docs = "https://github.com/bee-san/RustScan/wiki",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "cli", "network"},
    keywords = {"rustscan", "port", "scanner", "network", "nmap"},
    programs = {"rustscan"},
    xvm_enable = true,
    xpm = {
        linux = {
            -- Dependencies are platform-wide; the static x86_64 build does not
            -- use them, but the aarch64 GNU build requires both providers.
            deps = { runtime = {"xim:glibc@>=2.39", "xim:gcc-runtime@15.1.0"} },
            ["latest"] = { ref = "2.4.1" },
            ["2.4.1"] = {
                x86_64 = {
                    url = "https://github.com/bee-san/RustScan/releases/download/2.4.1/x86_64-linux-rustscan.tar.gz.zip",
                    sha256 = "f3a4365d939e3b81f25ba8c37852ce9ac9e938c3cc882c5b3e6fff6152c740be",
                },
                aarch64 = {
                    url = "https://github.com/bee-san/RustScan/releases/download/2.4.1/aarch64-linux-rustscan.zip",
                    sha256 = "4f49103e2dfc9e9709a36da2cd61f1f81613f8d0a203307f750439fc3ce39eae",
                },
            },
        },
        macosx = {
            source = "https://github.com/bee-san/RustScan/releases/download/${version}/${arch}-macos-rustscan.tar.gz.zip",
            ["latest"] = { ref = "2.4.1" },
            ["2.4.1"] = {
                sha256 = {
                    x86_64 = "fe31399b51c052279ac30038fb825947ed43dd81960ea3c97d4f201129e8553a",
                    aarch64 = "0709b9120090101969434f79eb4913c335f08b13febaf405b863ebe0ce81aeec",
                },
            },
        },
        windows = {
            deps = { runtime = {"xim:vcruntime"} },
            source = "https://github.com/bee-san/RustScan/releases/download/${version}/${arch}-windows-rustscan.exe.zip",
            ["latest"] = { ref = "2.4.1" },
            ["2.4.1"] = {
                sha256 = {
                    x86_64 = "e26c16f3adccb3c9dd737068941d1de850939b80193c5156218079582f5a7685",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    local windows = os.getenv("OS") == "Windows_NT"
        or tostring(pkginfo.install_file() or ""):match("%-windows%-rustscan%.exe%.zip$") ~= nil
    if not windows then return {"rustscan"} end
    -- The runtime provider owns its file set; do not pin a second DLL list.
    local crt = assert(pkginfo.dep_install_dir("xim:vcruntime"),
                       "rustscan: xim:vcruntime payload directory is missing")
    local dlls = fs.files(crt .. "/bin")
    assert(#dlls > 0, "rustscan: xim:vcruntime has no runtime files")
    local files = {"rustscan.exe"}
    for _, dll in ipairs(dlls) do
        files[#files + 1] = dll:gsub("\\", "/"):match("([^/]+)$")
    end
    return files, crt
end

function installed()
    local dir = pkginfo.install_dir()
    if not os.isfile(dir .. "/rustscan") and not os.isfile(dir .. "/rustscan.exe") then
        return false
    end
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local dir = pkginfo.install_dir()
    local parent = archive:match("^(.*)/[^/]+$") or "."
    local files, crt = required_files()
    if files[1] == "rustscan.exe" then
        payload.unpack()
        for i = 2, #files do
            os.cp(crt .. "/bin/" .. files[i], dir)
        end
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        local nested = archive:match("/([^/]+%.tar%.gz)%.zip$")
        if nested then
            local tarball = parent .. "/" .. nested
            if not os.isfile(tarball) then
                system.exec(string.format('unzip -q -o "%s" -d "%s"', archive, dir))
                tarball = dir .. "/" .. nested
            end
            system.exec(string.format('tar -xzf "%s" -C "%s"', tarball, dir))
            os.tryrm(dir .. "/" .. nested)
        elseif os.isfile(parent .. "/rustscan") then
            os.mv(parent .. "/rustscan", dir .. "/rustscan")
        else
            system.exec(string.format('unzip -q -o "%s" -d "%s"', archive, dir))
        end
        system.exec(string.format('chmod +x "%s/rustscan"', dir))
    end
    payload.require(files)
    return true
end

function config()
    xvm.add("rustscan", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("rustscan")
    return true
end
