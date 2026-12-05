package = {
    spec = "2",
    name = "gitoxide",
    description = "A fast, lean Git implementation in Rust, with gix and ein command-line tools",
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "development" },
    keywords = { "git", "rust", "gix", "ein" },
    licenses = { "MIT", "Apache-2.0" },
    repo = "https://github.com/GitoxideLabs/gitoxide",
    homepage = "https://github.com/GitoxideLabs/gitoxide",
    programs = { "gix", "ein" },
    xvm_enable = true,
    xpm = {
        linux = {
            source = "https://github.com/GitoxideLabs/gitoxide/releases/download/v${version}/gitoxide-max-pure-v${version}-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "0.62.0" },
            ["0.62.0"] = {
                sha256 = {
                    x86_64 = "bdd6fa1cb52cee3485d5febd9410da5685e2efce30e7053beb106eda0c7e271e",
                    aarch64 = "873ad5683073f9dfa3f4ae5bcfc5d7860f4d643266a8bdc28915a7e6355b2abe",
                },
            },
        },
        macosx = {
            source = "https://github.com/GitoxideLabs/gitoxide/releases/download/v${version}/gitoxide-max-pure-v${version}-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "0.62.0" },
            ["0.62.0"] = {
                sha256 = {
                    x86_64 = "c58a1b133151bac9e111746cfd87a2de4da295b20640bbe55d657dfc30caa7a1",
                    aarch64 = "e7519ad97ce2a72139c483069e0ee1ab23db342f7bde34f756698a02b0081067",
                },
            },
        },
        windows = {
            source = "https://github.com/GitoxideLabs/gitoxide/releases/download/v${version}/gitoxide-max-pure-v${version}-${arch}-pc-windows-msvc.zip",
            ["latest"] = { ref = "0.62.0" },
            ["0.62.0"] = {
                sha256 = {
                    x86_64 = "f7f4918b24b39b3d430ac0067b00a0575576a0cdc46b8c9440a26b0435a1b676",
                    aarch64 = "99979fa28cd6824d9ad914b212f73948853ff95e4e734662ee83809e5df1febb",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    local suffix = tostring(pkginfo.install_file()):match("%.zip$") and ".exe" or ""
    return { "gix" .. suffix, "ein" .. suffix, "LICENSE-MIT", "LICENSE-APACHE" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/"):match("([^/]+)$")
    local root = archive:gsub("%.tar%.gz$", ""):gsub("%.zip$", "")
    payload.unpack { extracted = root, strip = 1 }
    return payload.require(required_files())
end

function config()
    -- The archive ships gix and ein, not an executable named gitoxide.
    xvm.add("gitoxide", { type = "group" })
    local binding = "gitoxide@" .. pkginfo.version()
    for _, program in ipairs({ "gix", "ein" }) do
        xvm.add(program, { bindir = pkginfo.install_dir(), binding = binding })
    end
    return true
end

local function stored_version()
    local dir = pkginfo.install_dir():gsub("\\", "/")
    local namespace = dir:match("/([^/]+)%-x%-gitoxide/[^/]+$")
    if namespace and namespace ~= "xim" then
        return namespace .. ":" .. pkginfo.version()
    end
    return pkginfo.version()
end

function uninstall()
    for _, name in ipairs({ "gix", "ein", "gitoxide" }) do
        xvm.remove(name, stored_version())
    end
    return true
end
