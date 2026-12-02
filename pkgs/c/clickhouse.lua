-- ClickHouse's client release archive contains command symlinks only. The real
-- clickhouse executable is in common-static; install only that binary so users
-- can run `clickhouse client` without adding server configuration or a service.
package = {
    spec = "2",

    name = "clickhouse",
    description = "ClickHouse command-line client via `clickhouse client` (common-static executable only; no server setup)",
    homepage = "https://clickhouse.com/",
    authors = {"ClickHouse"},
    maintainers = {"ClickHouse"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/ClickHouse/ClickHouse",
    docs = "https://clickhouse.com/docs/",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"database", "cli", "tools"},
    keywords = {"clickhouse", "database", "analytics", "client", "sql"},

    programs = {"clickhouse"},
    xvm_enable = true,

    xpm = {
        linux = {
            source = {
                GLOBAL = "https://github.com/ClickHouse/ClickHouse/releases/download/v${version}-stable/clickhouse-common-static-${version}-${arch_alias}.tgz",
            },
            ["latest"] = { ref = "26.9.43.13" },
            ["26.9.43.13"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "61a65c645944c110fd8f1835131f3111fadd035926e79a89bc1df672c37805ac",
                    aarch64 = "a57887adcfcda9787e3989efeb5217b0c2c1f3b08ca432a11869fd077dba67dc",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")

function installed()
    return os.isfile(pkginfo.install_dir() .. "/clickhouse")
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then
        error("clickhouse: install_file is empty")
    end

    local dir = pkginfo.install_dir()
    local root = "clickhouse-common-static-" .. pkginfo.version()
    local normalized = archive:gsub("\\", "/")
    local parent = normalized:match("^(.*)/[^/]+$") or "."
    local extracted = parent .. "/" .. root .. "/usr/bin/clickhouse"
    local target = dir .. "/clickhouse"

    os.tryrm(dir)
    fs.mkdir_p(dir)

    -- Prefer the framework's extraction to avoid decompressing the large
    -- archive a second time; otherwise extract only the executable member.
    if os.isfile(extracted) then
        os.mv(extracted, target)
        os.tryrm(parent .. "/" .. root)
    elseif os.isfile(archive) then
        local member = root .. "/usr/bin/clickhouse"
        system.exec(string.format(
            [[tar -xzf "%s" -C "%s" --strip-components=3 "%s"]],
            normalized, dir, member))
    else
        error("clickhouse: neither common-static archive nor extracted executable exists")
    end

    if not os.isfile(target) then
        error("clickhouse: executable missing after extraction at " .. target)
    end
    system.exec(string.format([[chmod +x "%s"]], target))
    return true
end

function config()
    xvm.add("clickhouse", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("clickhouse")
    return true
end
