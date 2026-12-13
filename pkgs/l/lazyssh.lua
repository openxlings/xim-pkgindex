-- Official flat archives contain the executable, LICENSE and README.md.
-- Linux x86_64 needs GLIBC_2.34; aarch64 is statically linked.
-- Connections use the user's existing OpenSSH client (not available in this index).
package = {
    spec = "2",
    name = "lazyssh",
    description = "Interactive terminal SSH host manager for OpenSSH configuration",
    homepage = "https://github.com/Adembc/lazyssh",
    repo = "https://github.com/Adembc/lazyssh",
    docs = "https://github.com/Adembc/lazyssh#readme",
    authors = {"Adembc"},
    licenses = {"Apache-2.0"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"network", "tools", "tui"},
    keywords = {"ssh", "openssh", "terminal", "lazyssh"},
    programs = {"lazyssh"},
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/Adembc/lazyssh/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/Adembc/lazyssh/releases/download/${tag}/lazyssh_Linux_x86_64.tar.gz",
                        aarch64 = "https://github.com/Adembc/lazyssh/releases/download/${tag}/lazyssh_Linux_arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/Adembc/lazyssh/releases/download/${tag}/lazyssh_Darwin_x86_64.tar.gz",
                        aarch64 = "https://github.com/Adembc/lazyssh/releases/download/${tag}/lazyssh_Darwin_arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/Adembc/lazyssh/releases/download/${tag}/lazyssh_Windows_x86_64.zip",
                        aarch64 = "https://github.com/Adembc/lazyssh/releases/download/${tag}/lazyssh_Windows_arm64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            -- patchelf 0.18 corrupts this Go ELF when growing INTERP/RPATH.
            deps = {
                runtime = {"xim:glibc@>=2.34"},
                build = {"xim:patchelf@0.19.3"},
            },
            source = "https://github.com/Adembc/lazyssh/releases/download/v${version}/lazyssh_Linux_${arch_alias}.tar.gz",
            ["latest"] = {ref = "0.3.0"},
            ["0.3.0"] = {
                arch_alias = {x86_64 = "x86_64", aarch64 = "arm64"},
                sha256 = {
                    x86_64 = "3e87196faf748905f98062040d5a0e056de0e0eb0247413b70c2fc03c3928ad9",
                    aarch64 = "d859663160af7d7752ec7bccfa1b6dcff5cb2d2a03cfb1d04b3a1127171f5e35",
                },
            },
        },
        macosx = {
            source = "https://github.com/Adembc/lazyssh/releases/download/v${version}/lazyssh_Darwin_${arch_alias}.tar.gz",
            ["latest"] = {ref = "0.3.0"},
            ["0.3.0"] = {
                arch_alias = {x86_64 = "x86_64", aarch64 = "arm64"},
                sha256 = {
                    x86_64 = "8c06b27ddb51939570066682e4fcd55d2453cc6b6c6ca226cb617371f6a51279",
                    aarch64 = "43163742c109e73f2b71db682fe04fb25dac23e132edd6cf93752b26b408e8c8",
                },
            },
        },
        windows = {
            source = "https://github.com/Adembc/lazyssh/releases/download/v${version}/lazyssh_Windows_${arch_alias}.zip",
            ["latest"] = {ref = "0.3.0"},
            ["0.3.0"] = {
                arch_alias = {x86_64 = "x86_64", aarch64 = "arm64"},
                sha256 = {
                    x86_64 = "ca4353a910e453deb5de68c95d83aa8738ff0e52c4bff919f6d74dc27560a1df",
                    aarch64 = "dfba8c1b8b58cba68228511cec0419965689da48feb96f571351d83b696c86b3",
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
    return payload.present({"bin/lazyssh", "LICENSE", "README.md"})
        or payload.present({"bin/lazyssh.exe", "LICENSE", "README.md"})
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local windows = archive:match("%.zip$") ~= nil
    local exe = windows and "lazyssh.exe" or "lazyssh"
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    fs.mkdir_p(dir)
    if windows then
        payload.unpack{}
    else
        system.exec(string.format([[tar -xzf "%s" -C "%s"]], archive, dir))
    end
    payload.require({exe, "LICENSE", "README.md"})
    fs.mkdir_p(dir .. "/bin")
    os.mv(dir .. "/" .. exe, dir .. "/bin/" .. exe)
    payload.require({"bin/" .. exe, "LICENSE", "README.md"})
    return true
end

function config()
    xvm.add("lazyssh", {bindir = pkginfo.install_dir() .. "/bin"})
    return true
end

function uninstall()
    xvm.remove("lazyssh")
    return true
end
