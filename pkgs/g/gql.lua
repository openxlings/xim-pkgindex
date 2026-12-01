package = {
    spec = "2",
    name = "gql",
    description = "Query local Git repositories with a SQL-like query language",
    homepage = "https://github.com/AmrDeveloper/GQL",
    repo = "https://github.com/AmrDeveloper/GQL",
    docs = "https://amrdeveloper.github.io/GQL/",
    authors = { "AmrDeveloper" },
    licenses = { "MIT" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools" },
    keywords = { "git", "sql", "query", "gql" },
    programs = { "gql" },
    xvm_enable = true,
    xpm = {
        linux = {
            source = "https://github.com/AmrDeveloper/GQL/releases/download/${version}/gql-${arch}-linux.gz",
            ["latest"] = { ref = "0.43.0" },
            ["0.43.0"] = {
                sha256 = {
                    x86_64 = "9dc274bff767f656585909d1ba353a964872ad16ae2a19fda5262da49fa7f34e",
                    aarch64 = "53f053f67a530211d9cab87d9a2d48d5fda57e11fbbe424259dd6e6729643ccb",
                },
            },
        },
        macosx = {
            source = "https://github.com/AmrDeveloper/GQL/releases/download/${version}/gql-${arch}-macos.gz",
            ["latest"] = { ref = "0.43.0" },
            ["0.43.0"] = {
                sha256 = {
                    x86_64 = "07515473d7c2f61b95c6de41fc21de2a1ebe27324fc457a2aefbdd37eeaa2da4",
                    aarch64 = "5f5752c06cce98aca27f3e66803a52b00e1ff99e836b8d812b720e491864c2d4",
                },
            },
        },
        windows = {
            source = "https://github.com/AmrDeveloper/GQL/releases/download/${version}/gql-${arch}-windows.exe",
            ["latest"] = { ref = "0.43.0" },
            ["0.43.0"] = {
                sha256 = {
                    x86_64 = "54a6fcfe38233b5ff1efa69fe796e6638da20a70368d4f79337519c0bc699708",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

local function required_files()
    return { os.getenv("OS") == "Windows_NT" and "gql.exe" or "gql" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file() or ""):gsub("\\", "/")
    local dir = pkginfo.install_dir()
    local target = dir .. "/" .. required_files()[1]
    os.tryrm(dir)
    fs.mkdir_p(dir)
    if archive:match("%.exe$") and os.isfile(archive) then
        os.cp(archive, target)
    else
        local unpacked = archive:gsub("%.gz$", "")
        if unpacked ~= archive and os.isfile(unpacked) then
            os.mv(unpacked, target)
        elseif archive:match("%.gz$") and os.isfile(archive) then
            -- Raw gzip contains one binary, not a tar archive. Ignore its FNAME.
            shell.exec({ "sh", "-c", 'gzip -dc "$1" > "$2"', "_", archive, target })
        else
            error("gql: executable payload missing: " .. archive)
        end
        shell.exec({ "chmod", "+x", target })
    end
    payload.require(required_files())
    return true
end

function config()
    xvm.add("gql", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("gql")
    return true
end
