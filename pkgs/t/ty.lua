-- ty 0.0.113: official Astral release, verified 2026-11-29.
-- Linux uses static musl binaries (no interpreter or DT_NEEDED entries).
-- Unix tarballs contain ty-<target>/ty; the Windows zip contains ty.exe.
-- Windows x86_64 imports only OS DLLs. Windows aarch64 is deliberately absent:
-- its official binary requires VCRUNTIME140.dll, but xim:vcruntime is x64-only.
-- Keep releases manually maintained while ty is beta: recheck archive layouts,
-- runtime imports and type-check semantics before advancing latest.
package = {
    spec = "2",
    name = "ty",
    description = "An extremely fast Python type checker and language server, written in Rust",
    homepage = "https://docs.astral.sh/ty",
    authors = {"Astral"},
    maintainers = {"Astral"},
    licenses = {"MIT"},
    repo = "https://github.com/astral-sh/ty",
    docs = "https://docs.astral.sh/ty",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "dev",
    categories = {"python", "tools"},
    keywords = {"ty", "python", "type-checker", "language-server", "rust", "astral"},
    programs = {"ty"},
    xvm_enable = true,

    xpm = {
        linux = {
            ["latest"] = { ref = "0.0.113" },
            ["0.0.113"] = {
                x86_64 = {
                    url = "https://github.com/astral-sh/ty/releases/download/0.0.113/ty-x86_64-unknown-linux-musl.tar.gz",
                    sha256 = "398df5d060d0d783e5a4071b026066ef19e9ed8006c30d9c7765d652492f2d7c",
                },
                aarch64 = {
                    url = "https://github.com/astral-sh/ty/releases/download/0.0.113/ty-aarch64-unknown-linux-musl.tar.gz",
                    sha256 = "c615e25a5304d265e5705c12809d691548910a15b7a6157453ee54d56e350721",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "0.0.113" },
            ["0.0.113"] = {
                x86_64 = {
                    url = "https://github.com/astral-sh/ty/releases/download/0.0.113/ty-x86_64-apple-darwin.tar.gz",
                    sha256 = "2f9eeb377d2962eff3c66616dd46610caafe4c0f2ba69cf29de4ab7cf3d4a108",
                },
                aarch64 = {
                    url = "https://github.com/astral-sh/ty/releases/download/0.0.113/ty-aarch64-apple-darwin.tar.gz",
                    sha256 = "209a3a742a8cf8a02d5836f99c8e0f00c8465afa0721c01af4cecf3ed0802248",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "0.0.113" },
            ["0.0.113"] = {
                x86_64 = {
                    url = "https://github.com/astral-sh/ty/releases/download/0.0.113/ty-x86_64-pc-windows-msvc.zip",
                    sha256 = "4e7fed20d666339550b37c679d364ae04836702378d5d4ae0900f26cd05948b7",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

-- The official binary archives omit LICENSE; preserve the tagged upstream file:
-- https://github.com/astral-sh/ty/blob/0.0.113/LICENSE
local LICENSE = [[MIT License

Copyright (c) 2025 Astral Software Inc.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
]]

function installed()
    assert(type(payload.present) == "function", "ty requires the index payload module")
    return payload.present({ "ty", "LICENSE" }) or payload.present({ "ty.exe", "LICENSE" })
end

function install()
    assert(type(payload.require) == "function", "ty requires the index payload module")
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local windows = archive:match("%.zip$") ~= nil
    local exe = windows and "ty.exe" or "ty"
    if windows then
        payload.unpack{}
    else
        local stem = (archive:match("([^/]+)$") or ""):gsub("%.tar%.gz$", "")
        payload.unpack{ extracted = stem }
    end
    local license = assert(io.open(pkginfo.install_dir() .. "/LICENSE", "wb"))
    assert(license:write(LICENSE))
    assert(license:close())
    payload.require({ exe, "LICENSE" })
    return true
end

function config()
    xvm.add("ty", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("ty")
    return true
end
