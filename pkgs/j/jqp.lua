-- Official v0.8.0 flat archives contain jqp[.exe], LICENSE and README.md.
-- SHA256s match upstream checksums.txt and release asset digests. Queries run
-- through the embedded Go gojq implementation, not an external jq executable.
package = {
    spec = "2",
    name = "jqp",
    description = "A terminal playground for interactively exploring jq queries",
    homepage = "https://github.com/noahgorstein/jqp",
    authors = { "noahgorstein" },
    licenses = { "MIT" },
    repo = "https://github.com/noahgorstein/jqp",
    docs = "https://github.com/noahgorstein/jqp#readme",
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "cli" },
    keywords = { "json", "jq", "tui", "query" },
    programs = { "jqp" },
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/noahgorstein/jqp/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/noahgorstein/jqp/releases/download/${tag}/jqp_Linux_x86_64.tar.gz",
                        aarch64 = "https://github.com/noahgorstein/jqp/releases/download/${tag}/jqp_Linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/noahgorstein/jqp/releases/download/${tag}/jqp_Darwin_x86_64.tar.gz",
                        aarch64 = "https://github.com/noahgorstein/jqp/releases/download/${tag}/jqp_Darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/noahgorstein/jqp/releases/download/${tag}/jqp_Windows_x86_64.tar.gz",
                        aarch64 = "https://github.com/noahgorstein/jqp/releases/download/${tag}/jqp_Windows_arm64.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/noahgorstein/jqp/releases/download/v${version}/jqp_Linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.8.0" },
            ["0.8.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "66b2a100ff114a8bbe45a8e6052269fb2f4c61de4edd5ea57b763bf2ec7c6593",
                    aarch64 = "178a3d5ad64aefcabb0cf69435b70b23b13618ea71b829148223179b80ac101b",
                },
            },
        },
        macosx = {
            source = "https://github.com/noahgorstein/jqp/releases/download/v${version}/jqp_Darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.8.0" },
            ["0.8.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "8af39481eb9ccc2c69665bb89b8ee8fa3558acbc58f65be293832e69dc865c99",
                    aarch64 = "aa53c1fa492c3cd26258391c312a152a0768b578b7ac0074ffb1daf0b3d6046d",
                },
            },
        },
        windows = {
            source = "https://github.com/noahgorstein/jqp/releases/download/v${version}/jqp_Windows_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.8.0" },
            ["0.8.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "9d62970c1355705c7050788f70fe597f65f1fe808a7b29fc34876c90bf509c17",
                    aarch64 = "097fdb13c151c933f8e131c7d7429a14482df947c8343c425b60660625ba01bc",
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

local function required_files()
    return { os.getenv("OS") == "Windows_NT" and "jqp.exe" or "jqp", "LICENSE", "README.md" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then error("jqp: install_file is empty") end
    local dir = pkginfo.install_dir()
    local parent = archive:gsub("\\", "/"):match("^(.*)/[^/]+$") or "."
    local files = required_files()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    if os.isfile(archive) then
        if os.getenv("OS") == "Windows_NT" then
            local sysroot = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
            local systar = sysroot .. "\\System32\\tar.exe"
            -- exec-quoting-ok: cmd.exe needs the system tar executable as its first unquoted token
            system.exec(string.format('%s -xf "%s" -C "%s"',
                systar, winpath.native(archive), winpath.native(dir)))
        else
            shell.exec({ "tar", "-xf", archive, "-C", dir })
        end
    else
        -- Some clients remove the archive after pre-extracting its flat files.
        for _, name in ipairs(files) do
            if not os.isfile(parent .. "/" .. name) then
                error("jqp: missing extracted payload " .. parent .. "/" .. name)
            end
            os.mv(parent .. "/" .. name, dir .. "/" .. name)
        end
    end
    payload.require(files)
    if files[1] == "jqp" then shell.exec({ "chmod", "+x", dir .. "/jqp" }) end
    return true
end

function config()
    xvm.add("jqp", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("jqp")
    return true
end
