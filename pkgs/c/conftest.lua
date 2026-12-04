-- Conftest: test structured configuration with Open Policy Agent/Rego.
-- v0.71.1: all six official archives contain LICENSE, README.md and conftest[.exe]
-- at their root. Downloaded bytes match checksums.txt and GitHub asset digests.
-- Linux: static ELF; macOS: Mach-O; Windows: PE, each in x86_64 and arm64.
-- Upstream LICENSE explicitly grants Apache License 2.0 (GitHub says NOASSERTION).

package = {
    spec = "2",
    name = "conftest",
    description = "Test structured configuration files with Open Policy Agent and Rego",
    homepage = "https://www.conftest.dev/",
    authors = {"Conftest contributors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/open-policy-agent/conftest",
    docs = "https://www.conftest.dev/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"security", "testing", "tools"},
    keywords = {"conftest", "opa", "rego", "policy", "configuration"},
    programs = {"conftest"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/open-policy-agent/conftest/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/open-policy-agent/conftest/releases/download/${tag}/conftest_${version}_Linux_x86_64.tar.gz",
                            aarch64 = "https://github.com/open-policy-agent/conftest/releases/download/${tag}/conftest_${version}_Linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/open-policy-agent/conftest/releases/download/${tag}/conftest_${version}_Darwin_x86_64.tar.gz",
                            aarch64 = "https://github.com/open-policy-agent/conftest/releases/download/${tag}/conftest_${version}_Darwin_arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/open-policy-agent/conftest/releases/download/${tag}/conftest_${version}_Windows_x86_64.zip",
                            aarch64 = "https://github.com/open-policy-agent/conftest/releases/download/${tag}/conftest_${version}_Windows_arm64.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/open-policy-agent/conftest/releases/download/v${version}/conftest_${version}_Linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.71.1" },
            ["0.71.1"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "c3f6b2a753bd56e377a1e51a95ae3e057f926f2e9139f7d5b5dfbbaf810f7985",
                    aarch64 = "218c682e110ae7e826dc14a746a6f9b43eb782643dbe730b771fd305634e3f47",
                },
            },
        },
        macosx = {
            source = "https://github.com/open-policy-agent/conftest/releases/download/v${version}/conftest_${version}_Darwin_${arch_alias}.tar.gz",
            ["latest"] = { ref = "0.71.1" },
            ["0.71.1"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "a309853b5763c18486768157442d440248ee683b20a2aa1f6b28214e818bd780",
                    aarch64 = "e1cc50d2590b6c5e3da6912666a71264bae82d60bdd62d7ae2b99971ccc8eedd",
                },
            },
        },
        windows = {
            source = "https://github.com/open-policy-agent/conftest/releases/download/v${version}/conftest_${version}_Windows_${arch_alias}.zip",
            ["latest"] = { ref = "0.71.1" },
            ["0.71.1"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "34d623334b5e7ed4465bf62a4cb3b092684859cd3d224bbd390925a0852b922a",
                    aarch64 = "a96dd3eea3034b8d6f4fbccd721e5a296dbf5c302af0e32b0bd16ecb2fab69f0",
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
    local windows = os.getenv("OS") == "Windows_NT"
        or pkginfo.install_dir():match("^[A-Za-z]:") ~= nil
    return { windows and "conftest.exe" or "conftest", "LICENSE", "README.md" }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then error("conftest: install_file is empty") end
    local dir = pkginfo.install_dir()
    local files = required_files()

    -- Only copy this archive's files, never the shared download directory.
    if os.isfile(archive) then
        if archive:match("%.zip$") then
            payload.unpack{}
        else
            os.tryrm(dir)
            fs.mkdir_p(dir)
            shell.exec({"tar", "-xzf", archive, "-C", dir})
        end
    else
        -- Clients may remove the tarball after extracting beside install_file.
        local parent = archive:gsub("\\", "/"):match("^(.*)/[^/]+$") or "."
        os.tryrm(dir)
        fs.mkdir_p(dir)
        for _, file in ipairs(files) do
            if not os.isfile(parent .. "/" .. file) then
                error("conftest: missing extracted file " .. parent .. "/" .. file)
            end
            os.mv(parent .. "/" .. file, dir .. "/" .. file)
        end
    end
    if files[1] == "conftest" then
        shell.exec({"chmod", "+x", dir .. "/conftest"})
    end
    payload.require(files)
    return true
end

function config()
    xvm.add("conftest", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("conftest")
    return true
end
