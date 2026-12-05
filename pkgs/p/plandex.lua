-- CLI only: no server bootstrap, authentication, or shell configuration.
package = {
    spec = "2",
    name = "plandex",
    description = "AI coding agent CLI for large projects and real-world tasks",
    homepage = "https://plandex.ai",
    repo = "https://github.com/plandex-ai/plandex",
    docs = "https://docs.plandex.ai",
    licenses = {"MIT"},
    maintainers = {"https://github.com/plandex-ai/plandex/graphs/contributors"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"ai", "development", "tools"},
    keywords = {"plandex", "ai", "coding", "agent", "cli"},
    programs = {"plandex"},
    xvm_enable = true,

    -- Manually maintained: the pinned updater does not recognize cli/v2.2.1
    -- as a numeric release tag (check reports policy-required).
    xpm = {
        linux = {
            source = "https://github.com/plandex-ai/plandex/releases/download/cli/v${version}/plandex_${version}_linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.2.1" },
            ["2.2.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "2094c11700bef5dc87369214d3da6d9a8a76c1d2e51459045f0c8268fdaeabc9",
                    aarch64 = "5539441719cd8dc34f7209e5a04051540e748ff97d0d85b1cf79035b6cef7920",
                },
            },
        },
        macosx = {
            source = "https://github.com/plandex-ai/plandex/releases/download/cli/v${version}/plandex_${version}_darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.2.1" },
            ["2.2.1"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "4ce02e7b74246b30d979e9ee4502866104a40d559dd17c3c29e80e993b3d9df5",
                    aarch64 = "1fd4ee494e5ad9bfd19d1cea6e7cbce971500f7bec93aef826f6e09dde9e70e5",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

function installed()
    return payload.present({ "plandex" })
end

function install()
    local archive = tostring(pkginfo.install_file())
    local parent = archive:gsub("\\", "/"):match("^(.*)/[^/]+$") or "."
    local src = parent .. "/plandex"
    if not os.isfile(src) then
        error("plandex: extracted CLI missing: " .. src)
    end
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(src, dir .. "/plandex")
    payload.require({ "plandex" })
    return true
end

function config()
    xvm.add("plandex", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("plandex")
    return true
end
