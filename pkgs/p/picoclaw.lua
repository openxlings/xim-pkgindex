package = {
    spec = "2",
    name = "picoclaw",
    description = "Ultra-lightweight personal AI assistant CLI",
    homepage = "https://picoclaw.io",
    repo = "https://github.com/sipeed/picoclaw",
    docs = "https://github.com/sipeed/picoclaw#readme",
    authors = { "PicoClaw contributors" },
    licenses = { "MIT" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "ai" },
    keywords = { "picoclaw", "assistant", "agent", "cli" },
    programs = { "picoclaw" },
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/sipeed/picoclaw/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/sipeed/picoclaw/releases/download/${tag}/picoclaw_Linux_x86_64.tar.gz",
                        aarch64 = "https://github.com/sipeed/picoclaw/releases/download/${tag}/picoclaw_Linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/sipeed/picoclaw/releases/download/${tag}/picoclaw_Darwin_x86_64.tar.gz",
                        aarch64 = "https://github.com/sipeed/picoclaw/releases/download/${tag}/picoclaw_Darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/sipeed/picoclaw/releases/download/${tag}/picoclaw_Windows_x86_64.zip",
                        aarch64 = "https://github.com/sipeed/picoclaw/releases/download/${tag}/picoclaw_Windows_arm64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/sipeed/picoclaw/releases/download/v${version}/picoclaw_Linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.3.1" },
            ["0.3.1"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "86f0fe84aa55279352edbe13adfca484a03bcf189e2030b25e34628089069c3f",
                    aarch64 = "e78ab0de05d000698ff8b32458e71cb3134e52e9eaf540e3323a72e9914de060",
                },
            },
        },
        macosx = {
            source = "https://github.com/sipeed/picoclaw/releases/download/v${version}/picoclaw_Darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.3.1" },
            ["0.3.1"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "57d4621f912bec29912bd0cdb52658c7410fb0beaaac7fffc85083d264b55127",
                    aarch64 = "30266e4edd6b0dfb871c6ac58e69ffdf8039fc65f23f2612f8792f704930765b",
                },
            },
        },
        windows = {
            source = "https://github.com/sipeed/picoclaw/releases/download/v${version}/picoclaw_Windows_${arch_alias}.zip",
            ["latest"] = { ref = "0.3.1" },
            ["0.3.1"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "c76e4b9f3f95137b8cb58229e756538b12ed0fee0e4301a01b531626bf740af1",
                    aarch64 = "2c3c99f65696e9dcf0726b0867b3857a378704f14b097dd0076e16967f54f1c3",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

local function required_files()
    return { os.getenv("OS") == "Windows_NT" and "picoclaw.exe" or "picoclaw", "LICENSE", "README.md" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local dir = pkginfo.install_dir()
    local files = required_files()
    local windows = files[1] == "picoclaw.exe"

    -- Official archives are flat and also contain the web launcher. Install
    -- only the CLI and documentation, without onboarding or starting an agent.
    if windows then
        payload.unpack{}
        os.tryrm(dir .. "/picoclaw-launcher.exe")
    else
        os.tryrm(dir)
        fs.mkdir_p(dir)
        if os.isfile(archive) then
            shell.exec({ "tar", "-xzf", archive, "-C", dir, "picoclaw", "LICENSE", "README.md" })
        else
            -- POSIX clients may already have unpacked the flat archive beside it.
            local parent = archive:match("^(.*)/[^/]+$") or "."
            for _, name in ipairs(files) do
                local src = parent .. "/" .. name
                if not os.isfile(src) then error("picoclaw: missing extracted file " .. src) end
                os.mv(src, dir .. "/" .. name)
            end
        end
        shell.exec({ "chmod", "+x", dir .. "/picoclaw" })
    end
    return payload.require(files)
end

function config()
    xvm.add("picoclaw", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("picoclaw")
    return true
end
