package = {
    spec = "2",
    name = "nsq",
    description = "Realtime distributed messaging platform with daemons and command-line clients",
    homepage = "https://nsq.io",
    repo = "https://github.com/nsqio/nsq",
    docs = "https://nsq.io/overview/quick_start.html",
    maintainers = { "NSQ authors" },
    licenses = { "MIT" },
    type = "package",
    status = "stable",
    categories = { "messaging", "tools" },
    keywords = { "nsq", "queue", "pubsub", "distributed" },
    archs = { "x86_64", "aarch64" },
    programs = {
        "nsqd", "nsqlookupd", "nsqadmin", "nsq_stat", "nsq_tail",
        "nsq_to_file", "nsq_to_http", "nsq_to_nsq", "to_nsq",
    },
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/nsqio/nsq/releases",
            -- Upstream embeds its Go compiler version in asset names. These
            -- verified templates fail closed if a later release changes it;
            -- that suffix then needs a manually reviewed template update.
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/nsqio/nsq/releases/download/${tag}/nsq-${version}.linux-amd64.go1.21.5.tar.gz",
                        aarch64 = "https://github.com/nsqio/nsq/releases/download/${tag}/nsq-${version}.linux-arm64.go1.21.5.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/nsqio/nsq/releases/download/${tag}/nsq-${version}.darwin-amd64.go1.21.5.tar.gz",
                        aarch64 = "https://github.com/nsqio/nsq/releases/download/${tag}/nsq-${version}.darwin-arm64.go1.21.5.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/nsqio/nsq/releases/download/${tag}/nsq-${version}.windows-amd64.go1.21.5.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/nsqio/nsq/releases/download/v${version}/nsq-${version}.linux-${arch_alias}.go1.21.5.tar.gz",
            ["latest"] = { ref = "1.3.0" },
            ["1.3.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "eeeb62e003ca7c514b6cb6ef1bbe9d3754f14657ef276e3ebb54b5d57bd7988a",
                    aarch64 = "5a9527bc918d83c4a53bc54242e44d72351b960dd25e33db9cee8096cfc43c0c",
                },
            },
        },
        macosx = {
            source = "https://github.com/nsqio/nsq/releases/download/v${version}/nsq-${version}.darwin-${arch_alias}.go1.21.5.tar.gz",
            ["latest"] = { ref = "1.3.0" },
            ["1.3.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "84e45e5bb12cae1ce9653956c2f34dc0b2a49eabb8eaadc95d6f3a6591e01676",
                    aarch64 = "267f72b83f8fd385032047329018e8781c2bfe20d0a1e667c5c4312e4608cd23",
                },
            },
        },
        windows = {
            source = "https://github.com/nsqio/nsq/releases/download/v${version}/nsq-${version}.windows-${arch_alias}.go1.21.5.tar.gz",
            ["latest"] = { ref = "1.3.0" },
            ["1.3.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "5c61e44bc0bb9b978e30fed1d5c739449c2a432dd749f2539836b7f2e15cc86b",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    local ext = pkginfo.platform() == "windows" and ".exe" or ""
    local files = {}
    for _, name in ipairs(package.programs) do
        files[#files + 1] = "bin/" .. name .. ext
    end
    return files
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local stem = archive:match("([^/]+)%.tar%.gz$")
    assert(stem, "nsq: expected the official tar.gz archive")
    payload.unpack { extracted = stem }
    payload.require(required_files())
    return true
end

function config()
    -- The distribution has nine programs, but no executable named 'nsq'.
    xvm.add(package.name, { type = "group" })
    for _, name in ipairs(package.programs) do
        xvm.add(name, {
            bindir = pkginfo.install_dir() .. "/bin",
            binding = "nsq@" .. pkginfo.version(),
        })
    end
    return true
end

local function stored_version()
    local dir = pkginfo.install_dir():gsub("\\", "/")
    local store = dir:match("/([^/]+)/[^/]+$")
    local namespace = store and store:match("^(.-)%-x%-")
    local version = pkginfo.version()
    if namespace and namespace ~= "xim" then return namespace .. ":" .. version end
    return version
end

function uninstall()
    local version = stored_version()
    for _, name in ipairs(package.programs) do
        xvm.remove(name, version)
    end
    xvm.remove(package.name, version)
    return true
end
