-- Official v1.4.585 release archives are flat and contain fabric/fabric.exe.
-- SHA-256 values are from fabric_1.4.585_checksums.txt and GitHub asset digests.
package = {
    spec = "2",
    name = "fabric",
    description = "Open-source framework for augmenting humans with AI using reusable patterns",
    homepage = "https://github.com/danielmiessler/Fabric",
    repo = "https://github.com/danielmiessler/Fabric",
    docs = "https://github.com/danielmiessler/Fabric#readme",
    authors = {"Daniel Miessler"},
    licenses = {"MIT"},
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"ai", "cli", "tools"},
    keywords = {"fabric", "ai", "llm", "patterns", "prompts"},
    programs = {"fabric"},
    xvm_enable = true,

    -- Only verified upstream GLOBAL resources; no CN mirror is declared.
    extensions = {
        autoupdate = {
            source = "https://github.com/danielmiessler/Fabric/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/danielmiessler/Fabric/releases/download/${tag}/fabric_Linux_x86_64.tar.gz",
                            aarch64 = "https://github.com/danielmiessler/Fabric/releases/download/${tag}/fabric_Linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/danielmiessler/Fabric/releases/download/${tag}/fabric_Darwin_x86_64.tar.gz",
                            aarch64 = "https://github.com/danielmiessler/Fabric/releases/download/${tag}/fabric_Darwin_arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/danielmiessler/Fabric/releases/download/${tag}/fabric_Windows_x86_64.zip",
                            aarch64 = "https://github.com/danielmiessler/Fabric/releases/download/${tag}/fabric_Windows_arm64.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/fabric
                GLOBAL = "https://github.com/danielmiessler/Fabric/releases/download/v${version}/fabric_Linux_${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/fabric/releases/download/${version}/fabric_Linux_${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "1.4.588" },
            ["1.4.585"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "badf1ff2e650a8e7ee6b30c240d04ede4e247bb665334a0c9e01d5e6350172c1",
                    aarch64 = "7555046fce1c982fe3bb740177c5151b5a98f3b42de199d9a2c0c69df905aba5",
                },
                revision = 1,
            },
            ["1.4.588"] = {
                arch_alias = {
                    x86_64 = "x86_64",
                    aarch64 = "arm64",
                },
                sha256 = {
                    x86_64 = "b6b8820749e83650f0fbacba2892f58dcf225ddda5474158d9f66c12b58e33f5",
                    aarch64 = "fe88159aae6e93e3e3a4b369324b34862c0a2447eb7c7f0dfdcf107d4e1cf30b",
                },
            },
        },
        macosx = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/fabric
                GLOBAL = "https://github.com/danielmiessler/Fabric/releases/download/v${version}/fabric_Darwin_${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/fabric/releases/download/${version}/fabric_Darwin_${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "1.4.588" },
            ["1.4.585"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "1dd3d42217ba35724b7197afaa3cbad77a66b94b6d99f30842a163e37a7b7b3b",
                    aarch64 = "f120d65eebc17b242e44d1f29bbb98716d0f07f9c3b094e154a9009357fa7eef",
                },
                revision = 1,
            },
            ["1.4.588"] = {
                arch_alias = {
                    x86_64 = "x86_64",
                    aarch64 = "arm64",
                },
                sha256 = {
                    x86_64 = "132f3702a4b04d6b08a3712bbbb437235d9202cc015f77660619141f24cec0a5",
                    aarch64 = "5ee1f54c3664a4873f425a9dbc44bd2858453a6e12be91a38c89c34f0f8125d3",
                },
            },
        },
        windows = {
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/fabric
                GLOBAL = "https://github.com/danielmiessler/Fabric/releases/download/v${version}/fabric_Windows_${arch_alias}.zip",
                CN = "https://gitcode.com/xlings-res/fabric/releases/download/${version}/fabric_Windows_${arch_alias}.zip",
            },
            ["latest"] = { ref = "1.4.588" },
            ["1.4.585"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "6a2d84596fff7ca299d452edf1771053ad5f3a90f276dd447f79fdc64e6936f6",
                    aarch64 = "666fd2fb0d200316f12b1b68193457f0171d27c5910a82e5a0a872ebcaa809d4",
                },
                revision = 1,
            },
            ["1.4.588"] = {
                arch_alias = {
                    x86_64 = "x86_64",
                    aarch64 = "arm64",
                },
                sha256 = {
                    x86_64 = "ca1ae8d5a30735ccc4c76493291662e3d4d77c447b37cec23253a746bd2700ef",
                    aarch64 = "8a7ab33bab453b91a92b7d5a7d8be0cfab2af6cc7a11d00a8ccce7e96f898e20",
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
    return { exe, "LICENSE", "README.md", "README.ar.md", "README.zh.md", "CHANGELOG.md" }
end

function installed()
    return payload.present(required_files("fabric"))
        or payload.present(required_files("fabric.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file() or ""):gsub("\\", "/")
    if archive == "" or not os.isfile(archive) then
        error("fabric: archive not found: " .. archive)
    end
    local is_win = archive:match("%.zip$") ~= nil
    local dir = pkginfo.install_dir()
    if is_win then
        payload.unpack{}
    else
        -- Extract this archive only, never the shared flat runtimedir.
        os.tryrm(dir)
        fs.mkdir_p(dir)
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
        if os.isfile(dir .. "/fabric") then
            system.exec(string.format('chmod +x "%s/fabric"', dir))
        end
    end
    payload.require(required_files(is_win and "fabric.exe" or "fabric"))
    return true
end

function config()
    xvm.add("fabric", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("fabric")
    return true
end
