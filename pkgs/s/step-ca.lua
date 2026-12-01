-- Official v0.30.2 portable archives are flat: step-ca[.exe], LICENSE, README.md.
-- Linux amd64/arm64 are static ELF; macOS uses only OS libraries/frameworks;
-- Windows amd64 imports kernel32.dll. Upstream offers no Windows arm64 archive.
package = {
    spec = "2",
    name = "step-ca",
    description = "Private X.509 and SSH certificate authority with an ACME server",
    homepage = "https://smallstep.com/certificates/",
    repo = "https://github.com/smallstep/certificates",
    docs = "https://smallstep.com/docs/step-ca/",
    authors = {"Smallstep Labs"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"security", "tools"},
    keywords = {"certificate", "ca", "pki", "acme", "tls", "ssh"},
    programs = {"step-ca"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/smallstep/certificates/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/smallstep/certificates/releases/download/${tag}/step-ca_linux_${version}_amd64.tar.gz",
                        aarch64 = "https://github.com/smallstep/certificates/releases/download/${tag}/step-ca_linux_${version}_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/smallstep/certificates/releases/download/${tag}/step-ca_darwin_${version}_amd64.tar.gz",
                        aarch64 = "https://github.com/smallstep/certificates/releases/download/${tag}/step-ca_darwin_${version}_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/smallstep/certificates/releases/download/${tag}/step-ca_windows_${version}_amd64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/smallstep/certificates/releases/download/v${version}/step-ca_linux_${version}_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.30.2" },
            ["0.30.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "126615795bafe3f2d3f890e2d628fa6e2857315fb48d0671d34b23047cc37d73",
                    aarch64 = "43f79d1b0b8cab9895dbadd46b0a014006f682a6b1341e1fadf0be31d4b9f4b4",
                },
            },
        },
        macosx = {
            source = "https://github.com/smallstep/certificates/releases/download/v${version}/step-ca_darwin_${version}_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.30.2" },
            ["0.30.2"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "430fa9078bf5adafc92ee68244a5dc4cbbbb2bc190af9785ad962be39c552887",
                    aarch64 = "67bfba1bc440fca65ec820d4349b749f14ca72e37f22d9e80767159ebed1cca7",
                },
            },
        },
        windows = {
            source = "https://github.com/smallstep/certificates/releases/download/v${version}/step-ca_windows_${version}_${arch_alias}.zip",
            ["latest"] = { ref = "0.30.2" },
            ["0.30.2"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "89912b33a2100e21dab58ed2f8740e6b61556edf5cf135b860f713506f1ccb71",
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
    return {exe, "LICENSE", "README.md"}
end

function installed()
    return payload.present(required_files("step-ca"))
        or payload.present(required_files("step-ca.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file())
    local windows = archive:match("%.zip$") ~= nil
    if windows then
        payload.unpack()
    else
        local dir = pkginfo.install_dir()
        os.tryrm(dir)
        fs.mkdir_p(dir)
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
        system.exec(string.format('chmod +x "%s/step-ca"', dir))
    end
    payload.require(required_files(windows and "step-ca.exe" or "step-ca"))
    return true
end

function config()
    xvm.add("step-ca", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("step-ca")
    return true
end
