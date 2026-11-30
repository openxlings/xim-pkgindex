-- Official native GitHub MCP Server; no Docker or client configuration changes.
-- v2.3.0 checksums are from upstream github-mcp-server_2.3.0_checksums.txt.
-- Archives are flat: github-mcp-server[.exe], LICENSE, README.md.
package = {
    spec = "2",
    name = "github-mcp-server",
    description = "GitHub's official Model Context Protocol server",
    homepage = "https://github.com/github/github-mcp-server",
    repo = "https://github.com/github/github-mcp-server",
    docs = "https://github.com/github/github-mcp-server#readme",
    authors = {"GitHub"},
    maintainers = {"https://github.com/github/github-mcp-server/graphs/contributors"},
    licenses = {"MIT"},
    type = "package",
    status = "stable",
    categories = {"development", "tools"},
    keywords = {"github", "mcp", "model-context-protocol", "ai"},
    archs = {"x86_64", "aarch64"},
    programs = {"github-mcp-server"},
    xvm_enable = true,

    -- Upstream only: no unverified CN mirror or repackaged resource URL.
    extensions = {
        autoupdate = {
            source = "https://github.com/github/github-mcp-server/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/github/github-mcp-server/releases/download/${tag}/github-mcp-server_Linux_x86_64.tar.gz",
                            aarch64 = "https://github.com/github/github-mcp-server/releases/download/${tag}/github-mcp-server_Linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/github/github-mcp-server/releases/download/${tag}/github-mcp-server_Darwin_x86_64.tar.gz",
                            aarch64 = "https://github.com/github/github-mcp-server/releases/download/${tag}/github-mcp-server_Darwin_arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/github/github-mcp-server/releases/download/${tag}/github-mcp-server_Windows_x86_64.zip",
                            aarch64 = "https://github.com/github/github-mcp-server/releases/download/${tag}/github-mcp-server_Windows_arm64.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/github/github-mcp-server/releases/download/v${version}/github-mcp-server_Linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.3.0" },
            ["2.3.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "c420926e6a59bf29b18eb80c36f0f48fafb733c3c008bb1d487c294f4d3c6fd7",
                    aarch64 = "6f79d97406ab6ac5a19f418f25ad5eca2a739f8d651d3b59595cbb90c0b8b648",
                },
            },
        },
        macosx = {
            source = "https://github.com/github/github-mcp-server/releases/download/v${version}/github-mcp-server_Darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.3.0" },
            ["2.3.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "38acb7d9794fde8e0bfe808ac2e6e3c99cd5d8191b7704758da7f9e6a476edf4",
                    aarch64 = "dbe8322b27ab50af8e378e0ceebabb98512ac481e498bd5d239d95a8c2a8a93e",
                },
            },
        },
        windows = {
            source = "https://github.com/github/github-mcp-server/releases/download/v${version}/github-mcp-server_Windows_${arch_alias}.zip",
            ["latest"] = { ref = "2.3.0" },
            ["2.3.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "15b658171f82622975f9d72037c7ad1ce8a5124cd1d516925c19c908a5b646d8",
                    aarch64 = "0476af53024a9d9256737592b1e4b70cfb7bd815fd9d43cec4213b6b74856abf",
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

local function required_files(exe)
    return { exe, "LICENSE", "README.md" }
end

function installed()
    return payload.present(required_files("github-mcp-server"))
        or payload.present(required_files("github-mcp-server.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file() or ""):gsub("\\", "/")
    local parent = archive:match("^(.*)/[^/]+$") or "."
    local is_win = archive:match("%.zip$") ~= nil
    local exe = is_win and "github-mcp-server.exe" or "github-mcp-server"
    local dir = pkginfo.install_dir()
    local files = required_files(exe)

    if os.isfile(parent .. "/" .. exe) then
        os.tryrm(dir)
        fs.mkdir_p(dir)
        for _, file in ipairs(files) do
            if os.isfile(parent .. "/" .. file) then
                os.mv(parent .. "/" .. file, dir .. "/" .. file)
            end
        end
    elseif is_win then
        payload.unpack{}
    else
        error("github-mcp-server: extracted binary not found in " .. parent)
    end
    payload.require(files)
    if not is_win then
        shell.exec({ "chmod", "+x", dir .. "/" .. exe })
    end
    return true
end

function config()
    xvm.add("github-mcp-server", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("github-mcp-server")
    return true
end
