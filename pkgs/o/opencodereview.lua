-- OpenCodeReview — AI-powered code review CLI (`ocr`).
--
-- Raw single-file upstream binaries; the release sha256sum.txt values were
-- verified against downloaded assets for all six platform/architecture pairs.
-- Native review uses a configured model provider; deterministic delegation
-- (ocr delegate) needs no OCR credentials or model. Git >= 2.41 is required.
package = {
    spec = "2",

    name = "opencodereview",
    description = "AI-powered code review CLI with model-free delegation mode",
    homepage = "https://open-codereview.ai",
    authors = {"Alibaba"},
    maintainers = {"https://github.com/alibaba/open-code-review/graphs/contributors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/alibaba/open-code-review",
    docs = "https://open-codereview.ai/docs",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"devtools", "code-review", "cli", "tools"},
    keywords = {"opencodereview", "ocr", "code-review", "ai"},

    programs = {"ocr"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/alibaba/open-code-review/releases",
            resources = { GLOBAL = { url = {
                linux = {
                    x86_64 = "https://github.com/alibaba/open-code-review/releases/download/${tag}/opencodereview-linux-amd64",
                    aarch64 = "https://github.com/alibaba/open-code-review/releases/download/${tag}/opencodereview-linux-arm64",
                },
                macosx = {
                    x86_64 = "https://github.com/alibaba/open-code-review/releases/download/${tag}/opencodereview-darwin-amd64",
                    aarch64 = "https://github.com/alibaba/open-code-review/releases/download/${tag}/opencodereview-darwin-arm64",
                },
                windows = {
                    x86_64 = "https://github.com/alibaba/open-code-review/releases/download/${tag}/opencodereview-windows-amd64.exe",
                    aarch64 = "https://github.com/alibaba/open-code-review/releases/download/${tag}/opencodereview-windows-arm64.exe",
                },
            } } },
        },
    },

    xpm = {
        linux = {
            deps = { runtime = { "xim:git@>=2.41.0" } },
            latest = { ref = "1.14.8" },
            ["1.14.6"] = {
                x86_64 = {
                    url = "https://github.com/alibaba/open-code-review/releases/download/v1.14.6/opencodereview-linux-amd64",
                    sha256 = "a91fea039d7070f8155e8bdaac3b8324e97104fb510ac0fa97de40e622ee3fff",
                },
                aarch64 = {
                    url = "https://github.com/alibaba/open-code-review/releases/download/v1.14.6/opencodereview-linux-arm64",
                    sha256 = "14178ea02994a1857181ce8cba26cb0fd3ca7c9fbaf95cddd6e356d96314b9c3",
                },
            },
            ["1.14.8"] = {
                x86_64 = {
                    url = "https://github.com/alibaba/open-code-review/releases/download/v1.14.8/opencodereview-linux-amd64",
                    sha256 = "fd82b5ddc1599fbad0680231a74e5292d4d7158522642e06c9229ed6ef32365f",
                },
                aarch64 = {
                    url = "https://github.com/alibaba/open-code-review/releases/download/v1.14.8/opencodereview-linux-arm64",
                    sha256 = "09b9eef03fc433742ba224dfdc9036603ca4d4e5c9b58cb8716009332bded040",
                },
            },
        },
        -- xlings' xim:git package currently has no macOS build; macOS users need the host Git prerequisite.
        macosx = {
            latest = { ref = "1.14.8" },
            ["1.14.6"] = {
                x86_64 = {
                    url = "https://github.com/alibaba/open-code-review/releases/download/v1.14.6/opencodereview-darwin-amd64",
                    sha256 = "2b2e0ca708615f83970d3bb4713c6ac1a18bf22fb455816db33661ea3053bc9d",
                },
                aarch64 = {
                    url = "https://github.com/alibaba/open-code-review/releases/download/v1.14.6/opencodereview-darwin-arm64",
                    sha256 = "24d043eefd63dadfbf64b1dcc49eb3430bf63c518d6b4d7627985a4e5f0c87a8",
                },
            },
            ["1.14.8"] = {
                x86_64 = {
                    url = "https://github.com/alibaba/open-code-review/releases/download/v1.14.8/opencodereview-darwin-amd64",
                    sha256 = "0f9354d1d16b1d0bcd035a29c36227b6f29cfa347860f3dff64fd59953f2bdc5",
                },
                aarch64 = {
                    url = "https://github.com/alibaba/open-code-review/releases/download/v1.14.8/opencodereview-darwin-arm64",
                    sha256 = "efde9b9a0555b9ac3ede6a2ec478d5581cb9a0338769339275e604a097ec3ac4",
                },
            },
        },
        windows = {
            deps = { runtime = { "xim:git@>=2.41.0" } },
            latest = { ref = "1.14.8" },
            ["1.14.6"] = {
                x86_64 = {
                    url = "https://github.com/alibaba/open-code-review/releases/download/v1.14.6/opencodereview-windows-amd64.exe",
                    sha256 = "15793e1bc2ca115d42db6001888f51670166161b4cd8f45d46f5ab6a41cadf57",
                },
                aarch64 = {
                    url = "https://github.com/alibaba/open-code-review/releases/download/v1.14.6/opencodereview-windows-arm64.exe",
                    sha256 = "289a12a3595a42b3c9ca89d3f189ea7c69b2c602d2126c9094050cd43c6b81e6",
                },
            },
            ["1.14.8"] = {
                x86_64 = {
                    url = "https://github.com/alibaba/open-code-review/releases/download/v1.14.8/opencodereview-windows-amd64.exe",
                    sha256 = "5c5c6475c4c3131620c2f2dd33cba92fbe5e554430454cb0ba01e01c3fccd1a3",
                },
                aarch64 = {
                    url = "https://github.com/alibaba/open-code-review/releases/download/v1.14.8/opencodereview-windows-arm64.exe",
                    sha256 = "b37bf33b8ab822670813b68e30a190045b6d951888d32edc4fe6db928c205d2f",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")

local function executable_name()
    local file = tostring(pkginfo.install_file() or "")
    if file:lower():match("%.exe$") then
        return "ocr.exe"
    end
    return "ocr"
end

function installed()
    local dir = pkginfo.install_dir()
    return os.isfile(dir .. "/ocr") or os.isfile(dir .. "/ocr.exe")
end

function install()
    local src = tostring(pkginfo.install_file() or "")
    if src == "" or not os.isfile(src) then
        error("opencodereview: release executable not found: " .. src)
    end

    local dir = pkginfo.install_dir()
    local exe = executable_name()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(src, dir .. "/" .. exe)
    if exe == "ocr" then
        os.exec(string.format('chmod +x "%s"', dir .. "/" .. exe))
    end
    if not os.isfile(dir .. "/" .. exe) then
        error("opencodereview: installation did not produce " .. dir .. "/" .. exe)
    end
    return true
end

function config()
    xvm.add("ocr", { bindir = pkginfo.install_dir() })
    xvm.add(package.name, { type = "group" })
    return true
end

function uninstall()
    xvm.remove("ocr")
    xvm.remove(package.name)
    return true
end
