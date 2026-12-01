-- Official flat archives contain ali[.exe], LICENSE and README.md.
-- The load-testing UI is interactive: Enter starts a run, q quits. Installation
-- never starts a run or contacts a target. Upstream has no Windows arm64 asset.
package = {
    spec = "2",
    name = "ali",
    description = "Terminal HTTP load-testing tool with real-time latency charts",
    homepage = "https://github.com/nakabonne/ali",
    repo = "https://github.com/nakabonne/ali",
    docs = "https://github.com/nakabonne/ali#readme",
    authors = {"Ryo Nakao"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "development", "tools"},
    keywords = {"ali", "http", "load-testing", "benchmark", "terminal"},
    programs = {"ali"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/nakabonne/ali/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/nakabonne/ali/releases/download/${tag}/ali_${version}_linux_amd64.tar.gz",
                            aarch64 = "https://github.com/nakabonne/ali/releases/download/${tag}/ali_${version}_linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/nakabonne/ali/releases/download/${tag}/ali_${version}_darwin_amd64.tar.gz",
                            aarch64 = "https://github.com/nakabonne/ali/releases/download/${tag}/ali_${version}_darwin_arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/nakabonne/ali/releases/download/${tag}/ali_${version}_windows_amd64.tar.gz",
                        },
                    },
                    required = true,
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/nakabonne/ali/releases/download/v${version}/ali_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.8.0" },
            ["0.8.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "6bd43212f032528dd0a6c6db00035432051d1566d7af8ef0ef1b91a0b041705c",
                    aarch64 = "a71bb89dcf1ceb7431327bb7f162c7ad30c675d0e5b4cae183e83fac276212f4",
                },
            },
        },
        macosx = {
            source = "https://github.com/nakabonne/ali/releases/download/v${version}/ali_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.8.0" },
            ["0.8.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "44fc0ebabf919b41a741e6ff3537ae48fd8872387901b83e08d9bf76fba6c451",
                    aarch64 = "bd1fd8486da3333a5c994ff43a3f066edcfd922c678a29f5a9e02807177f4e64",
                },
            },
        },
        windows = {
            source = "https://github.com/nakabonne/ali/releases/download/v${version}/ali_${version}_windows_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.8.0" },
            ["0.8.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "4da3ef9d58bb46ac4a9910a143cf47c2362b3e2250d1bc675857ecb7d8e8ff06",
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
import("xim.pkgindex.shell")
import("xim.pkgindex.winpath")

local function is_windows()
    return os.getenv("OS") == "Windows_NT"
        or pkginfo.install_dir():match("^[A-Za-z]:") ~= nil
end

local function required_files()
    return { is_windows() and "ali.exe" or "ali", "LICENSE", "README.md" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then error("ali: install_file is empty") end
    local dir = pkginfo.install_dir()
    local files = required_files()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    if os.isfile(archive) then
        if is_windows() then
            local root = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
            -- exec-quoting-ok: System32 tar avoids MSYS drive-letter parsing.
            system.exec(root .. "\\System32\\tar.exe -xzf " .. shell.quote(winpath.native(archive))
                .. " -C " .. shell.quote(winpath.native(dir)))
        else
            shell.exec({"tar", "-xzf", archive, "-C", dir})
        end
    else
        -- Older clients can remove the archive after flat extraction.
        local parent = archive:gsub("\\", "/"):match("^(.*)/[^/]+$") or "."
        for _, file in ipairs(files) do
            if not os.isfile(parent .. "/" .. file) then
                error("ali: missing extracted file " .. parent .. "/" .. file)
            end
            os.mv(parent .. "/" .. file, dir .. "/" .. file)
        end
    end
    if not is_windows() then shell.exec({"chmod", "+x", dir .. "/ali"}) end
    payload.require(files)
    return true
end

function config()
    xvm.add("ali", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("ali")
    return true
end
