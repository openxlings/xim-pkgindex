-- Official 0.10.5 asset SHA256s match GitHub release digests and downloaded bytes.
-- Linux uses static musl binaries. Upstream publishes no macOS Intel or Windows
-- ARM64 asset for this release; the README's Intel macOS link is not an asset.
package = {
    spec = "2",
    name = "fselect",
    description = "Find files with SQL-like queries",
    homepage = "https://github.com/jhspetersson/fselect",
    repo = "https://github.com/jhspetersson/fselect",
    docs = "https://github.com/jhspetersson/fselect/blob/master/docs/usage.md",
    authors = { "jhspetersson" },
    licenses = { "MIT", "Apache-2.0" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools" },
    keywords = { "fselect", "find", "filesystem", "sql" },
    programs = { "fselect" },
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/jhspetersson/fselect/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/jhspetersson/fselect/releases/download/${tag}/fselect-x86_64-linux-musl.gz",
                        aarch64 = "https://github.com/jhspetersson/fselect/releases/download/${tag}/fselect-aarch64-linux-musl.gz",
                    },
                    macosx = {
                        aarch64 = "https://github.com/jhspetersson/fselect/releases/download/${tag}/fselect-aarch64-mac.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/jhspetersson/fselect/releases/download/${tag}/fselect-x86_64-win.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/jhspetersson/fselect/releases/download/${version}/fselect-${arch}-linux-musl.gz",
            ["latest"] = { ref = "0.10.5" },
            ["0.10.5"] = { sha256 = {
                x86_64 = "e3cd32dc0318b510be46f02fe4e59738292325b14c2dfe04396439cf36e6ccd0",
                aarch64 = "b56b867c409345ee77efc8a94ed3684f5a661f8b934601e8e7e906effa734df6",
            } },
        },
        macosx = {
            source = "https://github.com/jhspetersson/fselect/releases/download/${version}/fselect-${arch}-mac.gz",
            ["latest"] = { ref = "0.10.5" },
            ["0.10.5"] = { sha256 = {
                aarch64 = "499d75e104b8f42f1d6b734a1e276ad1ccddb7744e1e6d879a9a207d7af8b06a",
            } },
        },
        windows = {
            source = "https://github.com/jhspetersson/fselect/releases/download/${version}/fselect-${arch}-win.zip",
            ["latest"] = { ref = "0.10.5" },
            ["0.10.5"] = { sha256 = {
                x86_64 = "b63aa782084074a3957da195985ce2964d66326d45aab7e22875d83da745478e",
            } },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

local function required_files()
    return { os.getenv("OS") == "Windows_NT" and "fselect.exe" or "fselect" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local dir = pkginfo.install_dir()
    local files = required_files()
    if archive:match("%.zip$") then
        payload.unpack({ extracted = archive:match("([^/]+)%.zip$") })
    else
        local target = dir .. "/" .. files[1]
        local unpacked = archive:gsub("%.gz$", "")
        os.tryrm(dir)
        fs.mkdir_p(dir)
        if unpacked ~= archive and os.isfile(unpacked) then
            os.mv(unpacked, target)
        elseif archive:match("%.gz$") and os.isfile(archive) then
            -- Bare gzip carries FNAME=fselect, but clients may not unpack it.
            -- Always choose the canonical output name rather than relying on FNAME.
            shell.exec({ "sh", "-c", 'gzip -dc "$1" > "$2"', "_", archive, target })
        else
            error("fselect: gzip payload missing: " .. archive)
        end
        shell.exec({ "chmod", "+x", target })
    end
    payload.require(files)
    return true
end

function config()
    xvm.add("fselect", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("fselect")
    return true
end
