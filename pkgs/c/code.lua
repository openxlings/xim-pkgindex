-- sha256 is the official hash from the VS Code update API
-- (update.code.visualstudio.com/api/update/<platform>/stable/latest). Nil for
-- historical entries that predate checksum coverage; new versions must carry it.
local function _win_url(ver, sha256)
    return { url = string.format("https://update.code.visualstudio.com/%s/win32-x64-archive/stable", ver), sha256 = sha256 }
end
-- Linux: an archive per architecture (linux-x64, linux-arm64), each with its digest.
local function _linux_url(ver, x86_64, aarch64)
    local function asset(token, sha256)
        return { url = string.format("https://update.code.visualstudio.com/%s/linux-%s/stable", ver, token), sha256 = sha256 }
    end
    return { x86_64 = asset("x64", x86_64), aarch64 = asset("arm64", aarch64) }
end
local function _mac_url(ver, sha256)
    return { url = string.format("https://update.code.visualstudio.com/%s/darwin-universal/stable", ver), sha256 = sha256 }
end

package = {
    spec = "1",
    homepage = "https://code.visualstudio.com",

    name = "code",
    description = "Visual Studio Code",
    contributors = "https://github.com/microsoft/vscode/graphs/contributors",
    licenses = {"MIT"},
    repo = "https://github.com/microsoft/vscode",
    docs = "https://code.visualstudio.com/docs",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = { "editor", "tools" },
    keywords = { "vscode", "cross-platform" },
    date = "2024-9-01",

    hook_access = {"user"},
    xpm = {
        windows = {
            ["latest"] = { ref = "1.132.0" },
            ["1.132.0"] = _win_url("1.132.0", "98bd4a4721a5bd8534dbad8eaf9801f001ee36703a278c5d52d6036df8c7e503"),
            ["1.125.1"] = _win_url("1.125.1"),
            ["1.108.1"] = _win_url("1.108.1"),
            ["1.108.0"] = _win_url("1.108.0"),
            ["1.106.1"] = _win_url("1.106.1"),
            ["1.100.1"] = _win_url("1.100.1"),
            ["1.96.2"] = {
                url = string.format("https://update.code.visualstudio.com/%s/win32-x64-archive/stable", "1.96.2"),
                sha256 = "c6c2f97e5cb25a8b576b345f6b8f2021cc168f1726ee370f29d1dbd136ffe9f8",
            },
            ["1.93.1"] = _win_url("1.93.1"),
        },
        -- graphics-ok: on the host's loader, with the host's desktop stack (below).
        --
        -- INTENTIONALLY ON THE HOST LOADER. This is a decision, not an
        -- unfinished migration, and it is recorded here so the next sweep for
        -- payloads still using the host's ld-linux does not "fix" it.
        --
        -- Measured on the 1.108.0 payload: 27 external sonames with no provider
        -- in this index — libgtk-3, libgdk-3, libatk, libatk-bridge, libatspi,
        -- libdbus-1, libgbm, libsecret-1, libsoup-3.0, libwebkit2gtk-4.1,
        -- libnss3/libnspr4/libsmime3/libnssutil3, libudev, libcurl, libasound,
        -- libxkbfile, libXcomposite, libXdamage and friends. That is a desktop
        -- environment, not a dependency list.
        --
        -- Electron is designed to use the host's desktop stack: the portals,
        -- the theme, the a11y bus, the keyring and the GPU compositor all have
        -- to be the ones the user is logged into. Vendoring them would not make
        -- this package self-contained, it would make it a second, worse desktop.
        --
        -- And switching the interpreter without vendoring them is not a partial
        -- win either. Our glibc's ld.so has a cache path that exists on no
        -- machine, so PT_INTERP moving to it removes the host fallback outright
        -- (see jdk-temurin.lua for the measurement). `code` would stop starting.
        linux = {
            ["latest"] = { ref = "1.132.0" },
            ["1.132.0"] = _linux_url("1.132.0",
                "acdaf0fa557bda1720956ff65ca0de0965e92d68f97e2db22341984400937aed",
                "203e0959cb1e1f046e970a58b3fdf609c3ad5ecd3bdc22cd621332ed945b7079"),
            ["1.125.1"] = _linux_url("1.125.1",
                "119dd60ef898ea1409fb0160ab9508ea09f8ae6c41d3058b936aeb007e2ab223",
                "f8d2a9c3275edbd11939d224e7a2b670946d5f68870786f1b2e71a7948e85a96"),
            ["1.108.1"] = _linux_url("1.108.1",
                "a98b61899962a03e9f582c833df83b61fa393ea087cdc7a793c3638286cb5bb7",
                "ec3051c307509b4ea7cb144c477c0e1fee03aa59cfbd718bfeb31dabb8e9c53c"),
            ["1.108.0"] = _linux_url("1.108.0",
                "db4c9d0df1c5872dc13710bd6c71b52538326c563dcf1c5cf35100a4e561df09",
                "de66b49beb81b909464e275115b23401cc0672f5bc79b9c99e7ae102e4ba7447"),
            ["1.106.1"] = _linux_url("1.106.1",
                "cd0e871dac89cb8f20ff4be26515a6d846b73b2e742cb90b8528ee9baf071139",
                "631af6260a44ea75b507d882a6ef330c7a4a1e40ebd32cb981046336cabbded7"),
            ["1.100.1"] = _linux_url("1.100.1",
                "3d1f28b78b6292501865b17bcd446e46aa8cf5d4fe3c643b0fe96310aadf081f",
                "45c204103aaf16426b1cbeedaec97785e97828c3fab18d5b0fbaeabe070483de"),
            ["1.96.2"] = _linux_url("1.96.2",
                "2681040089faf143bed37246f2b0bc0787f6d342d878b1ec4b3737b38833c088",
                "33e93e2899f7a9c20d882d07b157d5fde6f1419f21c6bb95cd676d7a0412690e"),
            ["1.93.1"] = _linux_url("1.93.1",
                "4a8598a8016630229f26f243b653bc14b0cc28795038f55ea224543f149fe510",
                "e0bba475bb227f0b25b3b79aec3cc623f3603307db2ce34abc37f44dccb9a591"),
        },
        macosx = {
            ["latest"] = { ref = "1.132.0" },
            ["1.132.0"] = _mac_url("1.132.0", "5c9cc989a2916be9e1b83624c60e5f5e1ec9ddb1176b6b1c1e4d140ba06b9c2c"),
            ["1.125.1"] = _mac_url("1.125.1"),
            ["1.108.1"] = _mac_url("1.108.1"),
            ["1.108.0"] = _mac_url("1.108.0"),
            ["1.106.1"] = _mac_url("1.106.1"),
            ["1.100.1"] = _mac_url("1.100.1"),
            ["1.96.2"] = _mac_url("1.96.2"),
            ["1.93.1"] = _mac_url("1.93.1"),
        },
    }
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.libxpkg.log")

local function get_shortcut_dir()
    return {
        linux = tostring(os.getenv("HOME")) .. "/.local/share/applications",
        windows = tostring(os.getenv("APPDATA")) .. "/Microsoft/Windows/Start Menu/Programs"
    }
end

local shortcut_template = {
    linux = [[
[Desktop Entry]
Name=Visual Studio Code - [%s]
Comment=Code Editing. Redefined.
GenericName=Text Editor
Exec=%s
Icon=%s
Type=Application
StartupNotify=false
StartupWMClass=Code
Categories=TextEditor;Development;IDE;
MimeType=application/x-code-workspace;
Actions=new-empty-window;
Keywords=vscode;
]],
    windows = [[
TODO
]],
}

function install()
    if os.host() == "windows" then
        os.tryrm(pkginfo.install_dir())
        -- unzip the stable by powershell
        os.mv("stable", "stable.zip")
        -- avoid warning info by -ExecutionPolicy Bypass
        os.exec(string.format([[powershell -ExecutionPolicy Bypass -Command "Expand-Archive -Path stable.zip -DestinationPath '%s' -Force"]], pkginfo.install_dir()))
        os.tryrm("stable.zip")
    elseif os.host() == "macosx" then
        fs.extract("stable", ".")
        os.mv("Visual Studio Code.app", pkginfo.install_dir())
        os.tryrm("stable")
        -- One-time Gatekeeper prep on the freshly installed bundle. Both steps are
        -- best-effort: `xattr -rd` errors with EPERM on nested signed helper bundles
        -- (Code Helper.app), but de-quarantining the top-level bundle is enough for
        -- Gatekeeper. A partial failure must NOT abort install — otherwise config()'s
        -- xvm.add (the "installed" marker, see XPkgManager.installed -> xvm.has) never
        -- runs and every dependent install re-triggers this forever.
        local appdir = path.join(pkginfo.install_dir(), "Visual Studio Code.app")
        pcall(function()
            system.exec([[xattr -rd com.apple.quarantine "]] .. appdir .. [[" 2>/dev/null]])
        end)
        -- register app for first launch (Info.plist CFBundleIdentifier is com.microsoft.VSCode)
        local lsregister = "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
        pcall(function()
            system.exec(lsregister .. [[ -f "]] .. appdir .. [["]])
        end)
    else
        os.tryrm(pkginfo.install_dir())
        -- The download URL returns a file named "stable" with no extension,
        -- but it is actually a tar.gz. If auto-extraction didn't happen
        -- (because is_archive_ checks extensions), extract manually.
        if os.isfile("stable") then
            fs.extract("stable", ".")
            os.tryrm("stable")
        end
        if os.isdir("VSCode-linux-x64") then
            os.mv("VSCode-linux-x64", pkginfo.install_dir())
        end
        -- https://github.com/flathub/com.visualstudio.code/issues/223
        -- chrome-sandbox has to be root's and setuid. A recipe never runs sudo
        -- itself (an unattended install has no terminal to ask on, and waited
        -- there forever): it declares the steps; xlings asks once after the
        -- install, or keeps them for `xlings self doctor --fix`.
        local sandbox = path.join(pkginfo.install_dir(), "chrome-sandbox")
        if os.isfile(sandbox) then
            if system.admin_step then
                system.admin_step({"chown", "root:root", sandbox}, "VS Code's sandbox helper must be root's")
                system.admin_step({"chmod", "4755", sandbox}, "and setuid, for Chromium's sandbox")
            else
                log.warn("VS Code's sandbox helper needs root: sudo chown root:root %s && sudo chmod 4755 %s"
                         .. " (or run code --no-sandbox)", sandbox, sandbox)
            end
        end
    end
    return true
end

function config()
    local code_alias = "code"
    local appdir = pkginfo.install_dir()

    -- config desktop entry
    if os.host() == "windows" then
        code_alias = "code.cmd"
        -- Desktop / Start Menu shortcut is best-effort: a OneDrive-redirected
        -- Desktop (or missing dir) makes os.cp throw, which must NOT abort config
        -- before the xvm.add "installed" marker below — else code is never marked
        -- installed and every dependent install re-runs this forever.
        pcall(function()
            local lnk_filename = "Visual Studio Code - [" .. pkginfo.version() .. "]"
            create_windows_shortcut(
                lnk_filename,
                path.join(pkginfo.install_dir(), "code.exe"),
                path.join(pkginfo.install_dir(), "code.exe"),
                pkginfo.install_dir()
            )
            os.trycp(lnk_filename .. ".lnk", path.join("C:/Users", os.getenv("USERNAME"), "Desktop"))
            os.trymv(lnk_filename .. ".lnk", get_shortcut_dir()[os.host()])
        end)
    elseif os.host() == "macosx" then
        -- de-quarantine + lsregister are one-time install-time concerns now (see install()).
        -- config() stays idempotent: only resolve the bin path used for the xvm alias below.
        appdir = path.join(pkginfo.install_dir(), "Visual Studio Code.app", "Contents", "Resources", "app")
    else
        local desktop_info = desktop_shortcut_info()
        if not os.isfile(desktop_info.filepath) then
            log.debug("creating desktop shortcut...")
            fs.mkdir(path.directory(desktop_info.filepath))
            io.writefile(desktop_info.filepath, desktop_info.content)
        end
    end

    xvm.add("code", { bindir = path.join(appdir, "bin"), alias = code_alias })
    xvm.add("vscode", { bindir = path.join(appdir, "bin"), alias = code_alias, binding = "code@" .. pkginfo.version() })

    return true
end

function uninstall()
    xvm.remove("code")
    xvm.remove("vscode")
    if os.host() == "windows" then
        -- remove desktop shortcut
        local lnk_filename = "Visual Studio Code - [" .. pkginfo.version() .. "]"
        local lnk_path = path.join(get_shortcut_dir()[os.host()], lnk_filename .. ".lnk")
        log.debug("removing desktop shortcut - %s", lnk_path)
        os.tryrm(path.join("C:/Users", os.getenv("USERNAME"), "Desktop", lnk_filename .. ".lnk"))
        os.tryrm(lnk_path)
    elseif os.host() == "macosx" then
        -- TODO: clean cache files?
    else
        local desktop_info = desktop_shortcut_info()
        if os.isfile(desktop_info.filepath) then
            log.debug("removing desktop shortcut - %s", desktop_info.filepath)
            os.tryrm(desktop_info.filepath)
        end
    end
    return true
end

---

function desktop_shortcut_info()
    local filename = "vscode." .. pkginfo.version() .. ".xvm.desktop"
    local filepath = path.join(get_shortcut_dir()[os.host()], filename)
    local exec_path = string.format("%s/bin/code", pkginfo.install_dir())
    local icon_path = string.format("%s/resources/app/resources/linux/code.png", pkginfo.install_dir())

    return {
        filepath = filepath,
        content = string.format(
            shortcut_template[os.host()],
            pkginfo.version(), exec_path, icon_path
        )
    }
end

function create_windows_shortcut(name, target, icon, working_dir, arguments)
    -- 创建一个 .vbs 脚本的内容
    local vbs_content = string.format([[
Set WshShell = WScript.CreateObject("WScript.Shell")
Set shortcut = WshShell.CreateShortcut("%s.lnk")
shortcut.TargetPath = "%s"
shortcut.IconLocation = "%s"
shortcut.WorkingDirectory = "%s"
shortcut.Arguments = "%s"
shortcut.Description = "Shortcut for %s"
shortcut.Save
    ]], name, target, icon, working_dir, arguments or "", name)

    -- 保存为一个临时 .vbs 文件
    local vbs_path = "vscode.xim.vbs"
    local file = io.open(vbs_path, "w")
    file:write(vbs_content)
    file:close()

    -- 执行 .vbs 文件以创建快捷方式
    --
    -- cscript, NOT wscript, for the reason spelled out in shortcut-tool.lua:
    -- wscript is the GUI-mode script host, needs a window station, and in a
    -- non-interactive session never returns -- so the install hangs with
    -- nothing printed. Same call, same defect, found by sweeping for it after
    -- vc6 parked a windows-test job on shortcut-tool's copy.
    os.exec("cscript //Nologo //B " .. vbs_path)

    -- 删除临时的 .vbs 文件
    os.tryrm(vbs_path)

    log.debug("Shortcut created: " .. name .. ".lnk")
end