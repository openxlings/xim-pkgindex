-- WiX Toolset v5 as an xlings payload package.
--
-- Four NuGet packages rather than one, because that is how WiX ships and
-- because a consumer usually wants only the first:
--
--   wix                                  the `wix` command -- builds .msi and
--                                        bundle .exe from .wxs sources
--   WixToolset.BootstrapperApplications.wixext
--                                        the extension that provides WiX's
--                                        stock bootstrapper applications
--                                        (`bal:WixStandardBootstrapperApplication`)
--                                        to a bundle .wxs
--   WixToolset.BootstrapperApplicationApi headers + balutil.lib + mbanative.dll
--   WixToolset.DUtil                     headers + dutil.lib
--
-- The extension is what a bundle with the stock installer UI needs: `wix
-- build` takes it as `-ext <install_dir>/bal/wixext5/
-- WixToolset.BootstrapperApplications.wixext.dll`, a path, so no extension
-- cache under the user's profile is involved. Measured on windows-2022
-- (.github/workflows/wix-bundle.yml): a bundle using
-- `bal:WixStandardBootstrapperApplication` is refused without the extension
-- (WIX0200, exit 44) and builds with it. The bundle's file name matters: `wix`
-- refuses `-o setup.exe` (WIX0388, exit 388), because Windows applies
-- installer compatibility shims to an executable named like an installer. The last two are for projects
-- that build their OWN bootstrapper application (a custom installer UI)
-- rather than using WiX's stock one. They are here because a project that
-- needs them needs them at the same version as the tool, and splitting the
-- packages would make that somebody's job to remember.
--
-- THE NATIVE ARCHIVES NEED AN MSVC-ABI LINK AND THE WINDOWS IMPORT LIBRARIES.
-- balutil.lib and dutil.lib are compiled by MSVC (v14 toolset). Measured on
-- windows-2022 (mcpp#635, runs 1 and 2): a program that calls
-- `DutilInitialize` links and runs, exit 0, both under mcpp's default
-- Windows toolchain (lld-link, the `x86_64-windows-msvc` row) and under
-- `msvc@system` (MSVC 19.44.35228), once the Windows import libraries the
-- archives reference are named on the link. The link that ran named
--
--   user32 advapi32 ole32 oleaut32 shell32 shlwapi version crypt32 wininet
--   msi rpcrt4 uuid gdi32 comctl32 wintrust
--
-- and without them every unresolved symbol was a Windows import
-- (`MessageBoxA`, `RegOpenKeyExW`, `CoInitializeEx`), none a WiX symbol. A
-- MinGW link of the same archives fails on MSVC's security-cookie and mangled
-- `StringCch*` symbols.
--
-- WHY NOT `dotnet tool install wix`: that is the documented route and it
-- resolves a version range against nuget.org at install time, which is the
-- opposite of what a pinned payload is for. The .nupkg addresses below are the
-- same bytes that route would fetch, pinned by sha256.
--
-- The tool is a .NET 6 executable: `wix.exe` needs a Microsoft.NETCore.App 6.0
-- or newer runtime on the machine. That is deliberately NOT a dependency here
-- -- it is a Windows component with its own installer, and a package that
-- pretended to own it would be lying about what it installs. `wix --version`
-- says so clearly when it is missing.
package = {
    spec = "3",

    name = "wix",
    description = "WiX Toolset v5 — build Windows .msi packages and bundles from .wxs sources",

    maintainers = {"WiX Toolset Team"},
    licenses = {"MS-RL"},
    homepage = "https://wixtoolset.org",
    repo = "https://github.com/wixtoolset/wix",
    docs = "https://docs.firegiant.com/wix/",

    type = "package",
    -- x86_64 only, and the reason is in the payload rather than the tool:
    -- balutil.lib and dutil.lib are shipped under `build/native/v14/x64/`,
    -- so a custom bootstrapper can only be linked for x64. `wix.exe` itself
    -- is managed code and would run anywhere.
    archs = {"x86_64"},
    status = "dev",
    categories = {"tools", "packaging", "windows"},
    keywords = {"wix", "msi", "installer", "windows", "bundle", "wxs"},

    programs = {"wix"},

    xvm_enable = true,

    xpm = {
        windows = {
            -- Empty resource: this package fetches a SET of payloads and the
            -- framework's single-url download cannot express that. install()
            -- does it and checks every sha256 itself.
            --
            -- curl is a dependency for the same reason windows-sdk declares
            -- it: Windows has shipped one since 10 1803, but a recipe that
            -- downloads a pinned payload set should not leave the downloader
            -- itself to the host.
            --
            -- 7zip is here for exactly the same reason, and it took a failure
            -- to notice the asymmetry: the EXTRACTOR was still the host's.
            -- See the note above install().
            deps = { "xim:curl@8.21.0", "xim:7zip@26.02" },
            -- "5.0.2-1" is a recipe revision over the same WiX 5.0.2 release:
            -- it adds the BootstrapperApplications extension and the
            -- mbanative.dll anchor. An installation made under "5.0.2" before
            -- this change keeps the three payloads it fetched, because xlings
            -- does not run the install hook of a version that is already
            -- installed; a consumer that needs the extension pins "5.0.2-1".
            -- "5.0.2" stays resolvable for the consumers pinned to it.
            ["latest"] = { ref = "5.0.2-1" },
            ["5.0.2-1"] = { },
            ["5.0.2"] = { },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.log")
import("xim.libxpkg.xvm")
import("xim.libxpkg.path")

-- id: the nuget package id, lowercased -- which is also how the flat container
-- addresses it and how the .nupkg is named.
-- into: subdirectory of the install dir, mirroring the layout a consumer sees.
-- anchors: the files checked after extraction. Not a manifest -- anchors: an
-- archive that extracted to nothing still leaves a directory behind, and "the
-- directory exists" is not "the tool is there". A payload that serves two
-- purposes has one anchor per purpose: the bootstrapper API is both a link
-- input (balutil.lib) and a file a custom bootstrapper ships beside itself
-- (mbanative.dll), and either can be the half an extraction lost.
local PAYLOADS = {
    {
        id = "wix",
        into = "tool",
        sha256 = "f30ef0c74e2a986126539c5780be93ac24e8136eaf723b1937b26272703ae173",
        anchors = { "tools/net6.0/any/wix.exe" },
    },
    {
        id = "wixtoolset.bootstrapperapplications.wixext",
        into = "bal",
        sha256 = "29c693cee4862760281c06858cc14c4aaaf077bd38df13d0652468af4492d644",
        anchors = { "wixext5/WixToolset.BootstrapperApplications.wixext.dll" },
    },
    {
        id = "wixtoolset.bootstrapperapplicationapi",
        into = "bootstrapper",
        sha256 = "6e0d3c68a68dcedde4a3a68de896f124a7b19c4a823fac49856e2ee77cb16256",
        anchors = { "build/native/v14/x64/balutil.lib",
                    "runtimes/win-x64/native/mbanative.dll" },
    },
    {
        id = "wixtoolset.dutil",
        into = "dutil",
        sha256 = "aa4f0668044318820e6c31ffef9f4141830c9fd8ebbe038281329423916547fe",
        anchors = { "build/native/v14/x64/dutil.lib" },
    },
}

local VERSION = "5.0.2"

local function url_of(entry)
    return string.format(
        "https://api.nuget.org/v3-flatcontainer/%s/%s/%s.%s.nupkg",
        entry.id, VERSION, entry.id, VERSION)
end

local function winpath(p)
    return (p:gsub("/", "\\"))
end

local function sha256_of(file)
    local out = system.run(string.format('certutil -hashfile "%s" SHA256', file)).out or ""
    for line in out:gmatch("[^\r\n]+") do
        local hex = line:gsub("%s+", ""):lower()
        if #hex == 64 and hex:match("^%x+$") then return hex end
    end
    return nil
end

local function fetch_verified(entry, dir)
    local dst = path.join(dir, entry.id .. ".nupkg")
    local want = entry.sha256:lower()

    -- An already-present file still has to prove itself: a partial download
    -- from an interrupted run is also "a file that exists".
    if fs.is_file(dst) then
        if sha256_of(dst) == want then return true end
        fs.remove(dst)
    end

    log.info("wix: fetching " .. entry.id .. " " .. VERSION)
    -- pcall: curl -f exits non-zero on a 404 and system.exec raises on a
    -- non-zero exit, so without this a missing payload aborts with a stack
    -- trace instead of the message below.
    pcall(system.exec, string.format('curl -fsSL --retry 3 -o "%s" "%s"', dst, url_of(entry)))
    if not fs.is_file(dst) then
        log.error("wix: " .. entry.id .. " did not download")
        return false
    end
    local got = sha256_of(dst)
    if got ~= want then
        log.error("wix: " .. entry.id .. " sha256 is " .. tostring(got) .. ", expected " .. want)
        fs.remove(dst)
        return false
    end
    return true
end

-- Every payload in `dir`: asked of xlings by its digest, which fetches several at once, takes the other address
-- where one fails and keeps them in its cache. An xlings before 2026.12.31.1 has no fs.download: curl, one by one.
local function fetch_all(entries, dir)
    if not fs.download then
        for _, entry in ipairs(entries) do
            if not fetch_verified(entry, dir) then return false end
        end
        return true
    end
    local wanted = {}
    for i, entry in ipairs(entries) do
        wanted[i] = { url = url_of(entry), sha256 = entry.sha256 }
    end
    for i, file in ipairs(fs.download(wanted)) do
        fs.copy(file, path.join(dir, entries[i].id .. ".nupkg"))
    end
    return true
end

-- THE EXTRACTOR IS A DECLARED DEPENDENCY, like the downloader.
--
-- This hook used the host's `tar`. bsdtar has shipped in System32 since
-- Windows 10 1803, so it looked as safe as curl -- and the recipe had already
-- decided curl was NOT safe enough to leave to the host, declaring
-- `xim:curl` and guarding that with
-- `tests/w/test_wix.py::test_declares_the_downloader`. The extractor was the
-- one place the same standard was not applied, and nothing had ever exercised
-- it: test_wix.py is static-only, and until huxerui arrived no package in
-- either index pulled wix in, so install() had never run in CI at all.
--
-- The first consumer found it. Building `huxerui.huxerui` from source
-- provisions wix (upstream declares it in `[xlings.workspace]`) and on a clean
-- windows-latest runner:
--
--     E_INTERNAL: [wix] failed: install hook failed:
--     exec failed after 1 attempt(s): tar -xf "...wix.nupkg" -C "...\\tool"
--
-- WHAT THAT FAILURE ACTUALLY SHOWS, and it is not "tar is missing": `curl`
-- ran fine in the SAME hook moments earlier -- the .nupkg was downloaded and
-- sha-verified, which is the only reason execution reached tar at all. A
-- declared dependency was reachable where a host tool was not. Whatever the
-- mechanism, the remedy is the one this package already chose once: declare
-- the tool.
--
-- 7-Zip identifies an archive by content, so the `.nupkg` extension -- the
-- sole reason tar was picked over Expand-Archive originally -- stops being a
-- consideration. `-y` answers the overwrite prompt; `-o` takes no space.
local function extract(nupkg, dest)
    system.exec(string.format('7z x -y "%s" -o"%s"',
                              winpath(nupkg), winpath(dest)))
    return true
end

function installed()
    local idir = pkginfo.install_dir()
    for _, entry in ipairs(PAYLOADS) do
        for _, anchor in ipairs(entry.anchors) do
            if not fs.is_file(path.join(idir, entry.into, anchor)) then
                return false
            end
        end
    end
    return true
end

function install()
    local idir = pkginfo.install_dir()
    local work = path.join(idir, ".nupkg")
    fs.remove(idir)
    fs.mkdir(work)

    if not fetch_all(PAYLOADS, work) then return false end

    for _, entry in ipairs(PAYLOADS) do
        local dest = path.join(idir, entry.into)
        fs.mkdir(dest)
        if not extract(path.join(work, entry.id .. ".nupkg"), dest) then
            log.error("wix: " .. entry.id .. " could not be extracted")
            return false
        end
        for _, anchor in ipairs(entry.anchors) do
            if not fs.is_file(path.join(dest, anchor)) then
                log.error("wix: " .. entry.id .. " extracted without " .. anchor)
                return false
            end
        end
    end

    fs.remove(work)
    return installed()
end

function config()
    -- wix.exe is not alone in its directory: it loads runtimes/win-x64/native
    -- and x64/burn.exe from beside itself, so the bindir is that directory
    -- rather than a copy of the executable somewhere tidier.
    xvm.add("wix", {
        bindir = path.join(pkginfo.install_dir(), "tool", "tools", "net6.0", "any"),
    })
    return true
end

function uninstall()
    xvm.remove("wix")
    return true
end
