-- Official v1.33.1 release archives are flat, containing only zizmor[.exe].
-- SHA256 values match GitHub release asset digests and local archive hashes.
-- Linux GNU binaries need glibc >= 2.34 and libgcc_s.so.1 (both architectures);
-- declare their providers so xlings elfpatch binds the isolated runtime.
-- The Windows binary imports only Windows system DLLs (no VC runtime DLL).
package = {
    spec = "2",
    name = "zizmor",
    description = "Static analysis for GitHub Actions workflows and actions",
    homepage = "https://docs.zizmor.sh",
    repo = "https://github.com/zizmorcore/zizmor",
    docs = "https://docs.zizmor.sh/usage/",
    maintainers = {"zizmorcore"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"security", "ci", "tools"},
    keywords = {"zizmor", "github-actions", "workflow", "audit"},
    programs = {"zizmor"},
    xvm_enable = true,
    xpm = {
        linux = {
            source = "https://github.com/zizmorcore/zizmor/releases/download/v${version}/zizmor-${arch}-unknown-linux-gnu.tar.gz",
            deps = {
                runtime = {"xim:glibc@>=2.39", "xim:gcc-runtime@15.1.0"},
            },
            ["latest"] = { ref = "1.33.1" },
            ["1.33.1"] = {
                sha256 = {
                    x86_64 = "3e6a301c7a820a2501915f5a9de8c0486da82bdec7965f068477538a98743d43",
                    aarch64 = "aa487c792a7cbbe86e4f8dccd3b66de33b3b51813c090aaa0842d7ea08a3fc35",
                },
            },
        },
        macosx = {
            source = "https://github.com/zizmorcore/zizmor/releases/download/v${version}/zizmor-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "1.33.1" },
            ["1.33.1"] = {
                sha256 = {
                    x86_64 = "8b609d38243c6dd6ddd29bf93d02d886eb507383fe4735b1cde73e66e4de4f29",
                    aarch64 = "68516d45723aac36e9c87c47d56e8418009fcb919c6ceb44514d85b9d0c1c011",
                },
            },
        },
        windows = {
            source = "https://github.com/zizmorcore/zizmor/releases/download/v${version}/zizmor-${arch}-pc-windows-msvc.zip",
            ["latest"] = { ref = "1.33.1" },
            ["1.33.1"] = {
                sha256 = {
                    x86_64 = "f02ebeedf651da468b4de19d31f0609050af74e11be41dc46d82e355cf44f68b",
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

function installed()
    return payload.present({"zizmor"}) or payload.present({"zizmor.exe"})
end

function install()
    local archive = tostring(pkginfo.install_file() or ""):gsub("\\", "/")
    if archive == "" then
        error("zizmor: install_file is empty")
    end
    local dir = pkginfo.install_dir()
    local is_win = archive:match("%.zip$") ~= nil
    local exe = is_win and "zizmor.exe" or "zizmor"
    local parent = archive:match("^(.*)/[^/]+$") or "."

    -- The engine may have already extracted a flat archive into install_dir.
    if not os.isfile(dir .. "/" .. exe) then
        fs.mkdir_p(dir)
        if os.isfile(archive) then
            if is_win then
                payload.unpack{}
            else
                system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
            end
        elseif os.isfile(parent .. "/" .. exe) then
            os.mv(parent .. "/" .. exe, dir .. "/" .. exe)
        else
            error("zizmor: archive and extracted binary are missing: " .. archive)
        end
    end
    payload.require({exe})
    if not is_win then
        system.exec(string.format('chmod +x "%s"', dir .. "/" .. exe))
    end
    return true
end

function config()
    xvm.add("zizmor", {bindir = pkginfo.install_dir()})
    return true
end

function uninstall()
    xvm.remove("zizmor")
    return true
end
