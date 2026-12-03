-- Official portable archives, verified against the release asset SHA256 digests.
-- Windows ARM64 is deliberately omitted: 26.3.0 release notes exclude its
-- bundled Java runtime from the CVE-2026-114938 fix. Updates remain manual.
package = {
    spec = "2",
    name = "dbeaver",
    description = "DBeaver Community Edition - universal database manager and SQL editor",
    homepage = "https://dbeaver.io/",
    repo = "https://github.com/dbeaver/dbeaver",
    docs = "https://dbeaver.com/docs/dbeaver/",
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"database", "tools"},
    keywords = {"dbeaver", "sql", "database", "jdbc"},
    programs = {"dbeaver"},
    xvm_enable = true,
    xpm = {
        linux = {
            source = {
                GLOBAL = "https://github.com/dbeaver/dbeaver/releases/download/${version}/dbeaver-ce-${version}-linux-${arch}.tar.gz",
            },
            ["latest"] = { ref = "26.3.0" },
            ["26.3.0"] = {
                sha256 = {
                    x86_64 = "3d0653a4afbf0ffc7e7927ea793f1a59afb245c48702b5db757b83fd963a02d5",
                    aarch64 = "2141c907f7d43f402370ef7ac07fea8e88c7d05f8e533cb3e508a90d956c083f",
                },
            },
        },
        windows = {
            source = {
                GLOBAL = "https://github.com/dbeaver/dbeaver/releases/download/${version}/dbeaver-ce-${version}-windows-${arch}.zip",
            },
            ["latest"] = { ref = "26.3.0" },
            ["26.3.0"] = {
                sha256 = {
                    x86_64 = "ae9001ee2fc8a7caf37a505289b39c38d0603c5563376acc366c4d723a293797",
                },
            },
        },
        macosx = {
            source = {
                GLOBAL = "https://github.com/dbeaver/dbeaver/releases/download/${version}/dbeaver-ce-${version}-macos-${arch}.dmg",
            },
            ["latest"] = { ref = "26.3.0" },
            ["26.3.0"] = {
                sha256 = {
                    x86_64 = "50482819bc13f917c248f415d63c0a9731e85bff05c5e10b48803ff9149dc5dc",
                    aarch64 = "039e17ab96283211c8a649da4612036f305fe51978c84e4f7bf171cc95ec7eda",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function quote(s)
    return "'" .. s:gsub("'", "'\\''") .. "'"
end

local function required_files()
    local dir = pkginfo.install_dir()
    local root, executable, java, jvm = "", "dbeaver", "jre/bin/java", "jre/lib/server/libjvm.so"
    if os.isdir(dir .. "/DBeaver.app") then
        root = "DBeaver.app/Contents/Eclipse/"
        executable = "DBeaver.app/Contents/MacOS/dbeaver"
        java = "jre/Contents/Home/bin/java"
        jvm = "jre/Contents/Home/lib/server/libjvm.dylib"
    elseif os.isfile(dir .. "/dbeaver.exe") or os.isfile(dir .. "/jre/bin/java.exe") then
        executable, java, jvm = "dbeaver.exe", "jre/bin/java.exe", "jre/bin/server/jvm.dll"
    end
    return {
        executable, root .. "dbeaver.ini", root .. java, root .. jvm,
        root .. "configuration/config.ini",
        root .. "configuration/org.eclipse.equinox.simpleconfigurator/bundles.info",
        root .. "plugins/org.jkiss.dbeaver.launcher_1.0.66.202611300918.jar",
    }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive, dir = pkginfo.install_file(), pkginfo.install_dir()
    if archive:match("%.dmg$") then
        -- Keep the signed bundle intact under the package root, not /Applications.
        os.mkdir(dir)
        local mount = dir .. "/.mount"
        os.mkdir(mount)
        system.exec("/usr/bin/hdiutil attach -readonly -nobrowse -mountpoint " ..
            quote(mount) .. " " .. quote(archive))
        local ok, err = pcall(function()
            system.exec("/usr/bin/ditto " .. quote(mount .. "/DBeaver.app") ..
                " " .. quote(dir .. "/DBeaver.app"))
        end)
        system.exec("/usr/bin/hdiutil detach " .. quote(mount))
        os.tryrm(mount)
        if not ok then error(err) end
    else
        -- Linux tarballs and Windows portable zips both contain dbeaver/.
        -- Keep Eclipse plugins and the bundled Java runtime beside the launcher.
        payload.unpack{ extracted = "dbeaver", strip = 1 }
    end
    payload.require(required_files())
    return true
end

function config()
    local dir = pkginfo.install_dir()
    if os.isdir(dir .. "/DBeaver.app") then
        xvm.add("dbeaver", { bindir = dir .. "/DBeaver.app/Contents/MacOS" })
    else
        xvm.add("dbeaver", { bindir = dir })
    end
    return true
end

function uninstall()
    xvm.remove("dbeaver")
    return true
end
