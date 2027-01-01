-- curl, packaged for Windows and Linux.
--
-- Linux: a static build (OpenSSL, nghttp2, zlib; socks5h) made by this index
-- on each architecture (tools/res/build.sh curl). xlings asks a proxy's exit
-- where it is through it (identity tz = proxy), and what xlings runs comes
-- from the index, not from whatever the machine happens to have.
--
-- Windows: it also
-- ships with the OS (System32\curl.exe, since Windows 10 1803) -- but a
-- recipe that FETCHES things is a different consumer from a user typing curl.
-- windows-sdk and msvc download a pinned set of payloads and verify every
-- sha256; leaving the downloader itself to whatever the host happens to have
-- is the one host dependency left in an otherwise closed chain.
--
-- Upstream binaries from curl.se's own Windows page (the curl-for-win build
-- the project links from https://curl.se/windows/). The `_7` in the archive
-- name is that build's revision, not curl's -- the package version is curl's.
package = {
    spec = "1",

    name = "curl",
    description = "Command-line tool and library for transferring data with URLs",
    homepage = "https://curl.se/",
    maintainers = {"curl"},
    licenses = {"curl"},
    repo = "https://github.com/curl/curl",
    docs = "https://curl.se/docs/",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "network", "tools"},
    keywords = {"curl", "http", "download", "transfer", "network"},

    programs = {"curl"},
    xvm_enable = true,

    -- Platform version sets differ on purpose: Linux is this index's own
    -- static build, Windows curl.se's.
    platform_versions_diverge = true,

    xpm = {
        linux = {
            ["latest"] = { ref = "8.22.0" },
            ["8.22.0"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "5424e929cf8719bc3a15e186244452b0570f5d278d5d9dd1091137dc94007cee",
                    aarch64 = "94f4dcc5e302b7a887be563754a99c8bac362c194fb77d4c1ae61921d3d2eb6c",
                },
            },
        },
        -- Built by tools/res/native/macos-tools.py for macOS 14 and later: it links the system's libraries alone.
        macosx = {
            ["latest"] = { ref = "8.22.0" },
            ["8.22.0"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "87d8f17e68c7ddb33147b6cda6a9cbd44dc2ca1e17386d0ebf35c42a626a9eb9",
                },
            },
        },
        -- The command as an image, over mcpp-index's libcurl (tools/res/build.sh, `curl-openkal`).
        openkal = {
            deps = { runtime = { "xim:ca-certificates" }, runner = "xim:okrun@>=0.10.0" },
            ["latest"] = { ref = "8.24.0" },
            ["8.24.0"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/curl/releases/download/8.24.0/curl-8.24.0.okb",
                    CN     = "https://gitcode.com/xlings-res/curl/releases/download/8.24.0/curl-8.24.0.okb",
                },
                sha256 = "64a7b414c65be909bb7b29e10d155bea8ebcd51b0d9ccc79207fa156eadb3ad8",
            },
        },
        windows = {
            ["latest"] = { ref = "8.24.0" },
            ["8.24.0"] = {
                x86_64 = {
                    url = "https://curl.se/windows/dl-8.24.0_1/curl-8.24.0_1-win64-mingw.zip",
                    sha256 = "12ebcfb9d525207a0857bebbaa06e7d5864cce0c862ea8b26aaa58ee70698d4a",
                },
                aarch64 = {
                    url = "https://curl.se/windows/dl-8.24.0_1/curl-8.24.0_1-win64a-mingw.zip",
                    sha256 = "92f4639b44687f58b60bcb19ab5d96b2464becf765db1fa13c63354e47b9e1fa",
                },
            },
            ["8.21.0"] = {
                -- r1: curl.se's /windows/ directory keeps only the current
                -- curl-for-win build and pruned dl-8.21.0_7/ once 8.24.0_1
                -- shipped. Keep the published URL as GLOBAL and add the
                -- byte-identical Internet Archive mirror so xlings falls back
                -- automatically for consumers pinned to 8.21.0 (wix, msvc,
                -- windows-sdk).
                revision = 1,
                url = {
                    GLOBAL = "https://curl.se/windows/dl-8.21.0_7/curl-8.21.0_7-win64-mingw.zip",
                    CN = "https://web.archive.org/web/20260823203042id_/https://curl.se/windows/dl-8.21.0_7/curl-8.21.0_7-win64-mingw.zip",
                },
                sha256 = "e469dcdb219d0eca9236b01c7e4bb34fe04af3d4036d350829178dc60f241ae4",
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.log")

-- Locate the extracted archive directory on Windows without hardcoding a single
-- `<ver>_<rev>` build suffix: curl-for-win archives wrap their payload in
-- `curl-<ver>_<rev>-win64[a]-mingw/`.
local function windows_extracted_dir(file)
    local stem = (file:match("[^/\\]+$") or ""):gsub("%.zip$", "")
    local base = path.directory(file)
    if stem ~= "" and os.isdir(path.join(base, stem)) then
        return path.join(base, stem)
    end
    for _, d in ipairs(os.dirs(path.join(base, "curl-*"))) do
        if os.isfile(path.join(d, "bin", "curl.exe")) then
            return d
        end
    end
    return file:replace(".zip", "")
end

local function exe()
    return path.join(pkginfo.install_dir(), "bin", is_host("windows") and "curl.exe" or "curl")
end

local function is_image() return pkginfo.platform() == "openkal" end

function installed()
    if is_image() then return os.isfile(path.join(pkginfo.install_dir(), "curl.okb")) end
    return os.isfile(exe())
end

function install()
    local idir = pkginfo.install_dir()
    os.tryrm(idir)
    if is_image() then
        os.mkdir(idir)
        os.mv(pkginfo.install_file(), path.join(idir, "curl.okb"))
        return installed()
    end

    -- Windows: the framework extracts the zip next to the download; its
    -- top-level directory becomes the package root. Linux: the tarball's
    -- curl-<version>-linux-<arch>/.
    local extracted = is_host("windows")
        and windows_extracted_dir(pkginfo.install_file())
        or pkginfo.install_file():replace(".tar.gz", "")
    if not os.isdir(extracted) then
        log.error("curl: cannot find the extracted archive")
        return false
    end
    os.mv(extracted, idir)

    if not installed() then
        log.error("curl: unpacked, but " .. exe() .. " is not there")
        return false
    end
    return true
end

function config()
    if is_image() then
        -- One file for every system states no system's certificates: it is told the index's.
        xvm.add("curl", {
            file = "curl.okb", format = "ok",
            envs = { CURL_CA_BUNDLE = path.join(pkginfo.dep_install_dir("xim:ca-certificates"), "cacert.pem") },
        })
        return true
    end
    -- bin/, not the package root: on Windows libcurl-x64.dll and
    -- curl-ca-bundle.crt live beside the executable and are found relative
    -- to it.
    local config = { bindir = path.join(pkginfo.install_dir(), "bin") }
    if not is_host("windows") and not os.isfile("/etc/ssl/certs/ca-certificates.crt") then
        -- The static build looks where Debian, Ubuntu, Arch and Alpine keep
        -- the machine's CA bundle; elsewhere it is told (as git.lua does).
        for _, f in ipairs({"/etc/pki/tls/certs/ca-bundle.crt", "/etc/pki/ca-trust/extracted/pem/tls-ca-bundle.pem",
                            "/etc/ssl/ca-bundle.pem", "/etc/ssl/cert.pem"}) do
            if os.isfile(f) then
                config.envs = { CURL_CA_BUNDLE = f }
                break
            end
        end
    end
    xvm.add("curl", config)
    return true
end

function uninstall()
    xvm.remove("curl")
    return true
end
