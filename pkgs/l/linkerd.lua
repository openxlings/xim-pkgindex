-- Official Linkerd edge channel, not the vendor-supported stable distribution.
-- Raw upstream binaries: Linux ELFs are static (no DT_NEEDED); no cluster is
-- queried or modified by these hooks. See .agents/docs/linkerd.md for evidence.
package = {
    spec = "2",
    name = "linkerd",
    description = "Linkerd service mesh CLI (official edge development channel)",
    type = "package",
    licenses = {"Apache-2.0"},
    homepage = "https://linkerd.io",
    repo = "https://github.com/linkerd/linkerd2",
    archs = {"x86_64", "aarch64"},
    status = "dev",
    categories = {"kubernetes", "devops", "tools"},
    keywords = {"linkerd", "service-mesh", "kubernetes", "edge"},
    programs = {"linkerd"},
    xvm_enable = true,
    ci = { mirror = true },

    -- Keep upstream's channel-qualified version; never imply this is stable.
    xpm = {
        linux = {
            source = "https://github.com/linkerd/linkerd2/releases/download/${version}/linkerd2-cli-${version}-linux-${arch_alias}",
            ["latest"] = { ref = "edge-26.11.3" },
            ["edge-26.11.3"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "474466af61cb16b1d411032e75fe758055c8f31354bbd54be658ea8ff9055cb0",
                    aarch64 = "8ba38645ea8958fb763e7b040f8dc9c0074ed4eff61b1fc0cc2022c5452c7b3e",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "edge-26.11.3" },
            ["edge-26.11.3"] = {
                x86_64 = {
                    url = "https://github.com/linkerd/linkerd2/releases/download/edge-26.11.3/linkerd2-cli-edge-26.11.3-darwin",
                    sha256 = "a4aaf9fc2cfb00bee2a10686fe811466c7ca432ea8ede35aef7283ba3d0e7ff0",
                },
                aarch64 = {
                    url = "https://github.com/linkerd/linkerd2/releases/download/edge-26.11.3/linkerd2-cli-edge-26.11.3-darwin-arm64",
                    sha256 = "56ea9d82e9ad543b741bd0f0ce83eec2b8e1ddbb61b16895c0b053011f454889",
                },
            },
        },
        windows = {
            -- Upstream publishes x86_64 only, not Windows aarch64.
            ["latest"] = { ref = "edge-26.11.3" },
            ["edge-26.11.3"] = {
                x86_64 = {
                    url = "https://github.com/linkerd/linkerd2/releases/download/edge-26.11.3/linkerd2-cli-edge-26.11.3-windows.exe",
                    sha256 = "8656075726b883f06a52a970132269d4620f1c60c9d6bec63fa77a41db38bf45",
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

local function executable()
    return is_host("windows") and "linkerd.exe" or "linkerd"
end

function installed()
    return payload.present{ executable() }
end

function install()
    local src = pkginfo.install_file()
    assert(os.isfile(src), "linkerd: downloaded executable is missing")
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    local target = dir .. "/" .. executable()
    os.mv(src, target)
    if not is_host("windows") then
        system.exec(string.format('chmod +x "%s"', target))
    end
    return payload.require{ executable() }
end

function config()
    payload.require{ executable() }
    xvm.add("linkerd", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("linkerd")
    return true
end
