-- Official v0.8.3 tarballs are flat: LICENSE, README.md and kube-linter[.exe].
-- SHA256 values are verified against GitHub release-asset API digests.
package = {
    spec = "2",
    name = "kube-linter",
    description = "Offline static analysis of Kubernetes YAML and Helm charts for security and reliability",
    homepage = "https://kubelinter.io",
    repo = "https://github.com/stackrox/kube-linter",
    docs = "https://docs.kubelinter.io",
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"kubernetes", "security", "tools"},
    keywords = {"kube-linter", "kubernetes", "helm", "lint"},
    programs = {"kube-linter"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/stackrox/kube-linter/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/stackrox/kube-linter/releases/download/${tag}/kube-linter-linux.tar.gz",
                            aarch64 = "https://github.com/stackrox/kube-linter/releases/download/${tag}/kube-linter-linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/stackrox/kube-linter/releases/download/${tag}/kube-linter-darwin.tar.gz",
                            aarch64 = "https://github.com/stackrox/kube-linter/releases/download/${tag}/kube-linter-darwin_arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/stackrox/kube-linter/releases/download/${tag}/kube-linter-windows.tar.gz",
                            aarch64 = "https://github.com/stackrox/kube-linter/releases/download/${tag}/kube-linter-windows_arm64.tar.gz",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            ["latest"] = { ref = "0.8.3" },
            ["0.8.3"] = {
                x86_64 = {
                    url = "https://github.com/stackrox/kube-linter/releases/download/v0.8.3/kube-linter-linux.tar.gz",
                    sha256 = "1a6d8419b11971372971fdbc22682b684ebfb7cf1c39591662d1b6ca736c41df",
                },
                aarch64 = {
                    url = "https://github.com/stackrox/kube-linter/releases/download/v0.8.3/kube-linter-linux_arm64.tar.gz",
                    sha256 = "802e1b09eabd08f6f0a060a6b8ab2bf7bc7e6bf4f673bb2692303704c84b3e22",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "0.8.3" },
            ["0.8.3"] = {
                x86_64 = {
                    url = "https://github.com/stackrox/kube-linter/releases/download/v0.8.3/kube-linter-darwin.tar.gz",
                    sha256 = "c62e8af3c9df2557c7a3922119ea1b35597794737d1ccad493f63a0d66e7b8fc",
                },
                aarch64 = {
                    url = "https://github.com/stackrox/kube-linter/releases/download/v0.8.3/kube-linter-darwin_arm64.tar.gz",
                    sha256 = "6e3443a8ff8625a9fc31a38682c783988d7559018f7ff707a4f8c77c18c92f14",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "0.8.3" },
            ["0.8.3"] = {
                x86_64 = {
                    url = "https://github.com/stackrox/kube-linter/releases/download/v0.8.3/kube-linter-windows.tar.gz",
                    sha256 = "27132f8505d156e3877c6235970f567f47bedf11102f79fd6780d4ab536f6525",
                },
                aarch64 = {
                    url = "https://github.com/stackrox/kube-linter/releases/download/v0.8.3/kube-linter-windows_arm64.tar.gz",
                    sha256 = "23e6bf5fe694219187c24a01692acdfcfb077aac821cb3d5bdf393f5a536f599",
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
import("xim.pkgindex.winpath")

local function required_files(exe)
    return {exe, "LICENSE", "README.md"}
end

function installed()
    return payload.present(required_files("kube-linter"))
        or payload.present(required_files("kube-linter.exe"))
end

function install()
    local archive = pkginfo.install_file():gsub("\\", "/")
    local dir = pkginfo.install_dir()
    local windows = archive:match("kube%-linter%-windows") ~= nil
    local exe = windows and "kube-linter.exe" or "kube-linter"
    local files = required_files(exe)
    os.tryrm(dir)
    fs.mkdir_p(dir)
    if os.isfile(archive) then
        if windows then
            local root = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
            -- exec-quoting-ok: cmd.exe must see the system tar executable as its first token
            system.exec(string.format('%s\\System32\\tar.exe -xzf "%s" -C "%s"',
                root, winpath.native(archive), winpath.native(dir)))
        else
            system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
        end
    else
        -- The client may have already extracted the flat tarball beside it.
        local parent = archive:match("^(.*)/[^/]+$") or "."
        for _, file in ipairs(files) do
            os.mv(parent .. "/" .. file, dir .. "/" .. file)
        end
    end
    payload.require(files)
    if not windows then
        system.exec(string.format('chmod +x "%s"', dir .. "/" .. exe))
    end
    return true
end

function config()
    xvm.add("kube-linter", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("kube-linter")
    return true
end
