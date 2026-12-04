-- Official v1.99.0 archives and sha256sums.txt were checked for every target.
-- Upstream ships Windows amd64, but no Windows arm64 binary.
-- No Redis server or service is installed or started; configure the exporter
-- explicitly for your Redis/Valkey instance. --redis.addr= enables multi-target
-- mode without connecting to localhost when /metrics is scraped.
package = {
    spec = "2",
    name = "redis-exporter",
    description = "Prometheus exporter for Redis and Valkey metrics",
    homepage = "https://github.com/oliver006/redis_exporter",
    authors = {"Oliver"},
    licenses = {"MIT"},
    repo = "https://github.com/oliver006/redis_exporter",
    docs = "https://github.com/oliver006/redis_exporter#readme",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"monitoring", "tools"},
    keywords = {"prometheus", "redis", "valkey", "exporter", "metrics"},
    programs = {"redis_exporter"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/oliver006/redis_exporter/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/oliver006/redis_exporter/releases/download/${tag}/redis_exporter-v${version}.linux-amd64.tar.gz",
                            aarch64 = "https://github.com/oliver006/redis_exporter/releases/download/${tag}/redis_exporter-v${version}.linux-arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/oliver006/redis_exporter/releases/download/${tag}/redis_exporter-v${version}.darwin-amd64.tar.gz",
                            aarch64 = "https://github.com/oliver006/redis_exporter/releases/download/${tag}/redis_exporter-v${version}.darwin-arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/oliver006/redis_exporter/releases/download/${tag}/redis_exporter-v${version}.windows-amd64.zip",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/oliver006/redis_exporter/releases/download/v${version}/redis_exporter-v${version}.linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.99.0" },
            ["1.99.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "93c7949cb06ea7075cb3b67a8c60937848063d0c9f2ab0521857e44720735ac7",
                    aarch64 = "3b6959d384781caa83e2d434d867d4b9251ae0bdccb13098aadb7b3ce26669fe",
                },
            },
        },
        macosx = {
            source = "https://github.com/oliver006/redis_exporter/releases/download/v${version}/redis_exporter-v${version}.darwin-${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.99.0" },
            ["1.99.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "b22ea16e2a1b5f2a0f756c9d961d99b6ffdc768e6945967aa0a686547930f1a9",
                    aarch64 = "1b1e773d7c52cf5530d95ec2da1c73c25fab8b5e9c74b125ac598b4078d7d560",
                },
            },
        },
        windows = {
            archs = {"x86_64"},
            source = "https://github.com/oliver006/redis_exporter/releases/download/v${version}/redis_exporter-v${version}.windows-${arch_alias}.zip",
            ["latest"] = { ref = "1.99.0" },
            ["1.99.0"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "3bb7cb858edf121f87e17c675b3842e551f5237e39e09ebe2bb1655d99e410d1",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files(exe)
    return {exe, "LICENSE", "README.md"}
end

function installed()
    return payload.present(required_files("redis_exporter"))
        or payload.present(required_files("redis_exporter.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local stem = archive:match("([^/]+)$"):gsub("%.tar%.gz$", ""):gsub("%.zip$", "")
    local exe = archive:match("%.zip$") and "redis_exporter.exe" or "redis_exporter"
    payload.unpack{extracted = stem, strip = 1}
    return payload.require(required_files(exe))
end

function config()
    xvm.add(package.name, {type = "group"})
    xvm.add("redis_exporter", {
        bindir = pkginfo.install_dir(),
        binding = package.name .. "@" .. pkginfo.version(),
    })
    return true
end

function uninstall()
    xvm.remove("redis_exporter")
    xvm.remove(package.name)
    return true
end
