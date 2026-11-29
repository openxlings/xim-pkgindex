-- Official ZLS 0.17.0 archives are flat: zls (zls.exe on Windows),
-- LICENSE and README.md; Windows additionally ships zls.pdb.
-- SHA256 values are GitHub release asset digests, independently checked by
-- downloading all six official archives. Upstream also publishes minisigs:
-- https://github.com/zigtools/zls/releases/tag/0.17.0
--
-- ZLS and Zig must share a minor version; their patch versions may differ:
-- https://zigtools.org/zls/install/#zig-zls-version-compatibility
-- Existing xim:zig@0.17.1 is therefore compatible with ZLS 0.17.0.
-- Keep updates manual: the updater cannot advance the ZLS minor version and
-- its verified Zig dependency together. Do not publish a newer ZLS against
-- the old pinned compiler just because its release assets are available.

package = {
    spec = "2",
    name = "zls",
    description = "Zig language server providing completion, diagnostics and navigation through LSP",
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "development", "language-server" },
    keywords = { "zig", "lsp", "language-server", "editor" },
    homepage = "https://zigtools.org/zls/",
    repo = "https://github.com/zigtools/zls",
    docs = "https://zigtools.org/zls/install/",
    authors = { "zigtools contributors" },
    licenses = { "MIT" },
    programs = { "zls" },
    xvm_enable = true,
    ci = { mirror = true },
    xpm = {
        linux = {
            source = "https://github.com/zigtools/zls/releases/download/${version}/zls-${arch}-linux.tar.xz",
            deps = { runtime = { "xim:zig@0.17.1" } },
            ["latest"] = { ref = "0.17.0" },
            ["0.17.0"] = {
                sha256 = {
                    x86_64 = "dfa4514e1868803fdf2ae56832c88b9d400094d70ea6bb136b57bcc91af10258",
                    aarch64 = "0d314f3cab30da770328e1b8c84ab89bb308e56dbc26a85ac82429ff02b44873",
                },
            },
        },
        macosx = {
            source = "https://github.com/zigtools/zls/releases/download/${version}/zls-${arch}-macos.tar.xz",
            deps = { runtime = { "xim:zig@0.17.1" } },
            ["latest"] = { ref = "0.17.0" },
            ["0.17.0"] = {
                sha256 = {
                    x86_64 = "0801481ebf0027620db6729968c069401c7b80f376d35f9f91f480d72c393523",
                    aarch64 = "2e451358b4f7e2d4b1fccb65db177dbb321c5a98e95f67e09aa72d6ecfb39d20",
                },
            },
        },
        windows = {
            source = "https://github.com/zigtools/zls/releases/download/${version}/zls-${arch}-windows.zip",
            deps = { runtime = { "xim:zig@0.17.1" } },
            ["latest"] = { ref = "0.17.0" },
            ["0.17.0"] = {
                sha256 = {
                    x86_64 = "b0e557b13032322f530a818ea4eb899a51a2e738808397a8cf3868fd56b73972",
                    aarch64 = "98869d1d2e9532044a3bbb25be16a932041bdc2f422fe074cc499fd20d1b6f53",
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

local function required_files(windows)
    if windows then return { "zls.exe", "zls.pdb", "LICENSE", "README.md" } end
    return { "zls", "LICENSE", "README.md" }
end

function installed()
    return payload.present(required_files(false)) or payload.present(required_files(true))
end

function install()
    local archive = tostring(pkginfo.install_file() or ""):gsub("\\", "/")
    if archive == "" then error("zls: install_file is empty") end
    local dir = pkginfo.install_dir()
    local windows = archive:match("%.zip$") ~= nil
    local files = required_files(windows)
    os.tryrm(dir)
    fs.mkdir_p(dir)
    -- Never move the shared extraction directory: these archives have no root.
    if os.isfile(archive) then
        if windows then
            payload.unpack{}
        else
            system.exec(string.format('tar -xJf "%s" -C "%s"', archive, dir))
        end
    else
        local parent = archive:match("^(.*)/[^/]+$") or "."
        for _, file in ipairs(files) do
            local src = parent .. "/" .. file
            if not os.isfile(src) then error("zls: missing extracted file: " .. src) end
            os.mv(src, dir .. "/" .. file)
        end
    end
    payload.require(files)
    return true
end

function config()
    xvm.add("zls", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("zls")
    return true
end
