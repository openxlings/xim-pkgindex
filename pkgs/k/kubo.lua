-- Kubo v0.43.2: official ipfs/kubo release assets, verified against GitHub's
-- SHA256 asset digests and downloaded archives. No upstream install.sh is run.
-- Linux amd64 uses glibc (libc, libpthread, libdl, libresolv); arm64 is static.
-- Manual updates: re-audit CGO dependencies and archive license omissions on macOS.
package = {
    spec = "2",
    name = "kubo",
    description = "IPFS implementation with a content-addressed storage CLI",
    homepage = "https://ipfs.tech",
    repo = "https://github.com/ipfs/kubo",
    docs = "https://docs.ipfs.tech/reference/kubo/cli/",
    maintainers = {"IPFS"},
    -- Upstream LICENSE: older contributions are MIT-only, newer ones dual licensed.
    licenses = {"MIT", "Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"storage", "network", "cli"},
    keywords = {"ipfs", "kubo", "content-addressed", "storage"},
    programs = {"ipfs"},
    xvm_enable = true,
    xpm = {
        linux = {
            source = "https://github.com/ipfs/kubo/releases/download/v${version}/kubo_v${version}_linux-${arch_alias}.tar.gz",
            deps = {
                build = {"xim:patchelf@0.19.3"},
                runtime = {"xim:glibc@>=2.39"},
            },
            ["latest"] = { ref = "0.43.2" },
            ["0.43.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "94b3199660350530438be8bebf51e1e995d0bfae57184294c2f35b9a128378ca",
                    aarch64 = "5a9115f2d2ce64c60c3a9d0743c3e47d723bcd9b0fff76af730eab0b49c0be62",
                },
            },
        },
        macosx = {
            source = "https://github.com/ipfs/kubo/releases/download/v${version}/kubo_v${version}_darwin-${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.43.2" },
            ["0.43.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "134fd3c2923936ff0b725986a86123d7d735fc6847cfc0f9a14881207f03a169",
                    aarch64 = "62a0d2cdfdc831bb9e21b89d8d6c7cd1f3187ab42efc8a359482e7d9be75679a",
                },
            },
        },
        windows = {
            source = "https://github.com/ipfs/kubo/releases/download/v${version}/kubo_v${version}_windows-${arch_alias}.zip",
            ["latest"] = { ref = "0.43.2" },
            ["0.43.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "cca66dedb6bd80d5d6c7ca6b08e574f3a9c74a0f7057f8ddf18f2bb7b073f59f",
                    aarch64 = "7607e6f884fe4d4a4e2ebf8c76b58ca8ddb9c3b1cb84dddc29a799f7b99c4266",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.libxpkg.fs")
import("xim.pkgindex.payload")

-- The signed macOS release archives contain only kubo/ipfs, unlike Linux and
-- Windows. Preserve upstream's exact v0.43.2 license texts on every platform.
-- Source: https://github.com/ipfs/kubo/tree/v0.43.2 (LICENSE, LICENSE-MIT, LICENSE-APACHE).
local LICENSES = {
    ["LICENSE"] = [[This project is transitioning from an MIT-only license to a dual MIT/Apache-2.0 license. 
Unless otherwise noted, all code contributed prior to 2019-05-06 and not contributed by 
a user listed in [this signoff issue](https://github.com/ipfs/go-ipfs/issues/6302) is 
licensed under MIT-only. All new contributions (and past contributions since 2019-05-06) 
are licensed under a dual MIT/Apache-2.0 license.

MIT: https://www.opensource.org/licenses/mit
Apache-2.0: https://www.apache.org/licenses/LICENSE-2.0
]],
    ["LICENSE-MIT"] = [[The MIT License (MIT)

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in
all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
THE SOFTWARE.
]],
    ["LICENSE-APACHE"] = [[Licensed under the Apache License, Version 2.0 (the "License"); you may not use this file except in compliance with the License. You may obtain a copy of the License at

http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific language governing permissions and limitations under the License.
]],
}

local function required_files(exe)
    return {exe, "LICENSE", "LICENSE-MIT", "LICENSE-APACHE"}
end

function installed()
    return payload.present(required_files("ipfs")) or payload.present(required_files("ipfs.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    local exe = archive:match("%.zip$") and "ipfs.exe" or "ipfs"
    payload.unpack{ extracted = "kubo", strip = 1 }
    local dir = pkginfo.install_dir()
    for name, text in pairs(LICENSES) do
        if not os.isfile(dir .. "/" .. name) then
            local file = assert(io.open(dir .. "/" .. name, "wb"))
            assert(file:write(text))
            assert(file:close())
        end
    end
    -- These are upstream build/install helpers, not runtime payload.
    os.tryrm(dir .. "/install.sh")
    os.tryrm(dir .. "/build-log")
    if exe == "ipfs" then
        fs.chmod(dir .. "/ipfs", "+x")
    end
    payload.require(required_files(exe))
    return true
end

function config()
    xvm.add("kubo", { type = "group" })
    xvm.add("ipfs", { bindir = pkginfo.install_dir(), binding = "kubo@" .. pkginfo.version() })
    return true
end

function uninstall()
    xvm.remove("ipfs")
    xvm.remove("kubo")
    return true
end
