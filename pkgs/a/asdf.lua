-- asdf's official v0.20.2 archives contain only the root-level asdf binary.
-- SHA256 values were computed from the four downloaded official assets and
-- matched GitHub's release-asset SHA256 digests; upstream publishes MD5 sidecars,
-- not a SHA256 manifest. Those MD5 sidecars were also compared successfully.
-- Install the manager only: no shell integration, plugins, shims or PATH edits.

package = {
    spec = "2",
    name = "asdf",
    description = "Extendable version manager for multiple programming languages",
    homepage = "https://asdf-vm.com",
    repo = "https://github.com/asdf-vm/asdf",
    docs = "https://asdf-vm.com/guide/getting-started.html",
    authors = {"asdf-vm"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "development"},
    keywords = {"asdf", "version-manager", "runtime"},
    programs = {"asdf"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/asdf-vm/asdf/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/asdf-vm/asdf/releases/download/${tag}/asdf-${tag}-linux-amd64.tar.gz",
                        aarch64 = "https://github.com/asdf-vm/asdf/releases/download/${tag}/asdf-${tag}-linux-arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/asdf-vm/asdf/releases/download/${tag}/asdf-${tag}-darwin-amd64.tar.gz",
                        aarch64 = "https://github.com/asdf-vm/asdf/releases/download/${tag}/asdf-${tag}-darwin-arm64.tar.gz",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/asdf
                GLOBAL = "https://github.com/asdf-vm/asdf/releases/download/v${version}/asdf-v${version}-linux-${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/asdf/releases/download/${version}/asdf-v${version}-linux-${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "0.20.2" },
            ["0.20.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "6d45e6fab12f50a259b5643adf06a2e77af30a87300b4402440eda09af467a6d",
                    aarch64 = "356e135a608bdfba34038c1f18c4b82434d7b6d546e30dbf372c61baaa2f442c",
                },
                revision = 1,
            },
        },
        macosx = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/asdf
                GLOBAL = "https://github.com/asdf-vm/asdf/releases/download/v${version}/asdf-v${version}-darwin-${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/asdf/releases/download/${version}/asdf-v${version}-darwin-${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "0.20.2" },
            ["0.20.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "fc5574d5dba4a324337952e0f023fe91a2fefa8a7c86af012eb7cb62094e9900",
                    aarch64 = "81638f812ec0e6bf8fe6f446f92a270f5682d001d1b15aa93e87fe6805e4ab3c",
                },
                revision = 1,
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

-- The binary-only release archives omit the upstream MIT notice. Preserve it
-- with the installed binary (asdf-vm/asdf, LICENSE at tag v0.20.2).
local LICENSE = [[The MIT License (MIT)

Copyright (c) 2014 Akash Manohar J

Permission is hereby granted, free of charge, to any person obtaining a copy of
this software and associated documentation files (the "Software"), to deal in
the Software without restriction, including without limitation the rights to
use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of
the Software, and to permit persons to whom the Software is furnished to do so,
subject to the following conditions:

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

local FILES = { "asdf", "LICENSE" }

function installed()
    return payload.present(FILES)
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then error("asdf: install_file is empty") end
    local dir = pkginfo.install_dir()
    local parent = archive:match("^(.*)/[^/]+$") or "."
    os.tryrm(dir)
    fs.mkdir_p(dir)
    if os.isfile(archive) then
        system.exec(string.format('tar -xzf "%s" -C "%s" asdf', archive, dir))
    elseif os.isfile(parent .. "/asdf") then
        os.mv(parent .. "/asdf", dir .. "/asdf")
    else
        error("asdf: neither release archive nor extracted asdf binary exists")
    end
    payload.require({ "asdf" })
    system.exec(string.format('chmod +x "%s/asdf"', dir))
    local license = assert(io.open(dir .. "/LICENSE", "w"))
    assert(license:write(LICENSE))
    assert(license:close())
    payload.require(FILES)
    return true
end

function config()
    xvm.add("asdf", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("asdf")
    return true
end
