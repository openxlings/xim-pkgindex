-- Mage's six official v1.17.2 archives were downloaded on 2026-12-03.
-- SHA256 matched both mage_1.17.2_checksums.txt and GitHub asset digests.
-- Each archive contains only LICENSE and mage (mage.exe on Windows), at root.
-- Linux binaries are static Go ELFs; no shared-library runtime is required.
--
-- Running Go task definitions DOES require a separately installed Go toolchain.
-- Users select their project's compiler via PATH, MAGEFILE_GOCMD or -gocmd.
-- Do not install a compiler from hooks or force xim:go: its current recipe is
-- x86_64-only and its macOS asset is arm64, unlike Mage's full native matrix.

package = {
    spec = "2",
    name = "mage",
    description = "Go-based task runner; requires a separately installed Go toolchain",
    homepage = "https://magefile.org",
    authors = {"Nate Finch", "Mage contributors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/magefile/mage",
    docs = "https://magefile.org",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"build", "automation", "tools"},
    keywords = {"mage", "go", "task", "make", "build"},
    programs = {"mage"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/magefile/mage/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/magefile/mage/releases/download/${tag}/mage_${version}_Linux-64bit.tar.gz",
                            aarch64 = "https://github.com/magefile/mage/releases/download/${tag}/mage_${version}_Linux-ARM64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/magefile/mage/releases/download/${tag}/mage_${version}_macOS-64bit.tar.gz",
                            aarch64 = "https://github.com/magefile/mage/releases/download/${tag}/mage_${version}_macOS-ARM64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/magefile/mage/releases/download/${tag}/mage_${version}_Windows-64bit.zip",
                            aarch64 = "https://github.com/magefile/mage/releases/download/${tag}/mage_${version}_Windows-ARM64.zip",
                        },
                    },
                    required = true,
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/magefile/mage/releases/download/v${version}/mage_${version}_Linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.17.2" },
            ["1.17.2"] = {
                arch_alias = { x86_64 = "64bit", aarch64 = "ARM64" },
                sha256 = {
                    x86_64 = "b1dd189f5a4d38484176dd5be3b651eb7cbc0b78eaf4bb9715738aa24edec644",
                    aarch64 = "5a88f89b52a0270a60c1fd57f964d24af78ac21c6848642f05db1300fe193980",
                },
            },
        },
        macosx = {
            source = "https://github.com/magefile/mage/releases/download/v${version}/mage_${version}_macOS-${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.17.2" },
            ["1.17.2"] = {
                arch_alias = { x86_64 = "64bit", aarch64 = "ARM64" },
                sha256 = {
                    x86_64 = "bb43eec76388b1445c4ce019c5ac3bb305a56f77c5f580c5067871ff01ea7741",
                    aarch64 = "5fd6f61170bb7584a4ca3ce4fd01137fe5a8edaf6c096d9f2ad30754d1d92797",
                },
            },
        },
        windows = {
            source = "https://github.com/magefile/mage/releases/download/v${version}/mage_${version}_Windows-${arch_alias}.zip",
            ["latest"] = { ref = "1.17.2" },
            ["1.17.2"] = {
                arch_alias = { x86_64 = "64bit", aarch64 = "ARM64" },
                sha256 = {
                    x86_64 = "970bc6efa76d6dc7285098a7033f4e6c83c18dc02f80548ae8de8dc5586e0445",
                    aarch64 = "eb58be3a8d0ed96303b4f0f1ec921697fb3f4fae5c4aa4242911254e8ba4f7b0",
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

local function required_files(exe)
    return {exe, "LICENSE"}
end

function installed()
    return payload.present(required_files("mage"))
        or payload.present(required_files("mage.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" or not os.isfile(archive) then
        error("mage: archive not found: " .. archive)
    end
    local dir = pkginfo.install_dir()
    local is_win = archive:match("%.zip$") ~= nil
    local exe = is_win and "mage.exe" or "mage"

    if is_win then
        payload.unpack{}
    else
        -- Flat archives must not pick up unrelated files from runtimedir.
        os.tryrm(dir)
        fs.mkdir_p(dir)
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
        system.exec(string.format('chmod +x "%s/mage"', dir))
    end
    payload.require(required_files(exe))
    return true
end

function config()
    xvm.add("mage", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("mage")
    return true
end
