-- SeaweedFS 4.55: standard upstream weed binaries (not full/large_disk variants).
-- All five flat archives were downloaded and matched the release API SHA256
-- digests. Linux x86_64/aarch64 ELFs are static, without a dynamic section;
-- Windows x86_64 imports only kernel32.dll. No extra runtime is required.
-- Install only the CLI: never start servers, install services, create config,
-- or touch storage data. Users must configure authentication and networking
-- before explicitly starting any storage, filer, S3, or other service.

package = {
    spec = "2",
    name = "seaweedfs",
    description = "Distributed storage system for blobs, files, and objects with an S3 interface",
    homepage = "https://seaweedfs.com",
    authors = {"SeaweedFS contributors"},
    maintainers = {"seaweedfs"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/seaweedfs/seaweedfs",
    docs = "https://github.com/seaweedfs/seaweedfs/wiki",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"storage", "server", "tools"},
    keywords = {"seaweedfs", "weed", "storage", "s3", "filesystem"},
    programs = {"weed"},
    xvm_enable = true,

    -- Only verified upstream resources; no CN or xlings-res mirror is claimed.
    extensions = {
        autoupdate = {
            source = "https://github.com/seaweedfs/seaweedfs/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/seaweedfs/seaweedfs/releases/download/${tag}/linux_amd64.tar.gz",
                            aarch64 = "https://github.com/seaweedfs/seaweedfs/releases/download/${tag}/linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/seaweedfs/seaweedfs/releases/download/${tag}/darwin_amd64.tar.gz",
                            aarch64 = "https://github.com/seaweedfs/seaweedfs/releases/download/${tag}/darwin_arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/seaweedfs/seaweedfs/releases/download/${tag}/windows_amd64.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/seaweedfs/seaweedfs/releases/download/${version}/linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "4.56" },
            ["4.55"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "f156c609eeaf9e5fcfeea33fd70411222005f83760aa95893c9d58eff006b45c",
                    aarch64 = "ced87c09a2a5e87c7c94fd25e36c421670b97fded064026738a69f13ee8c7b96",
                },
            },
            ["4.56"] = {
                arch_alias = {
                    x86_64 = "amd64",
                    aarch64 = "arm64",
                },
                sha256 = {
                    x86_64 = "a8e88eddf8d3d11bcc1ed9da13f005a62f30d2c960d0f33e1ad1c34642223a77",
                    aarch64 = "34b9eaada26c42c73de8a76c12810ceede0803ac9afb608c9beca83a53fb032e",
                },
            },
        },
        macosx = {
            source = "https://github.com/seaweedfs/seaweedfs/releases/download/${version}/darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "4.56" },
            ["4.55"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "8dcd08c745157fc11a4c066e5f34968736495a4ab1ed252b690652be697faea4",
                    aarch64 = "f2cc8368d4dc50265390803efd70e6ba77c242962902bd81a5e9520f0d262eca",
                },
            },
            ["4.56"] = {
                arch_alias = {
                    x86_64 = "amd64",
                    aarch64 = "arm64",
                },
                sha256 = {
                    x86_64 = "c9039368c0fbca1f87860c4b12fba44fcb5f8b1332712f7e26200702a067d193",
                    aarch64 = "46186e35caa72780d563b6f1f6bdb56d4fc0d4f0d6d2fa62085baca29a3e3f62",
                },
            },
        },
        windows = {
            source = "https://github.com/seaweedfs/seaweedfs/releases/download/${version}/windows_${arch_alias}.zip",
            ["latest"] = { ref = "4.56" },
            ["4.55"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "12dac2e97997aafb423e9cca3e4d6c9420eacac0291470c7a8b720b6c621f3f2",
                },
            },
            ["4.56"] = {
                arch_alias = {
                    x86_64 = "amd64",
                },
                sha256 = {
                    x86_64 = "b794397c569fbfc8395db88473a48cc8d28442d2f59156455f4d33159fba2fd1",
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

local POSIX_FILES = { "weed" }
local WINDOWS_FILES = { "weed.exe" }

function installed()
    return payload.present(POSIX_FILES) or payload.present(WINDOWS_FILES)
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local parent = archive:match("^(.*)/[^/]+$") or "."
    local windows = archive:match("%.zip$") ~= nil
    local files = windows and WINDOWS_FILES or POSIX_FILES
    local dir = pkginfo.install_dir()

    -- The tarballs contain weed at the archive root, pre-extracted beside it.
    -- A zip not already extracted uses payload's absolute Windows system tar.
    if os.isfile(parent .. "/" .. files[1]) then
        os.tryrm(dir)
        fs.mkdir_p(dir)
        os.mv(parent .. "/" .. files[1], dir .. "/" .. files[1])
    elseif windows then
        payload.unpack{}
    else
        error("seaweedfs: extracted weed binary not found in " .. parent)
    end
    if not windows then
        shell.exec({ "chmod", "+x", dir .. "/weed" })
    end
    return payload.require(files)
end

function config()
    xvm.add("weed", { bindir = pkginfo.install_dir() })
    xvm.add("seaweedfs", { type = "group" })
    return true
end

function uninstall()
    xvm.remove("weed")
    xvm.remove("seaweedfs")
    return true
end
