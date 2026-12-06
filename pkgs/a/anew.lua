-- anew - append stdin lines only when the destination does not already contain them.
-- Archive SHA256 values were calculated from the upstream v0.1.1 release assets.
package = {
    spec = "2",

    name = "anew",
    description = "Append lines from stdin to a file while skipping duplicates",
    homepage = "https://github.com/tomnomnom/anew",
    authors = {"Tom Hudson"},
    licenses = {"MIT"},
    repo = "https://github.com/tomnomnom/anew",

    type = "package",
    archs = {"x86_64"},
    status = "stable",
    categories = {"cli", "developer-tools", "tools"},
    keywords = {"anew", "append", "deduplicate", "stdin", "file"},

    programs = {"anew"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/tomnomnom/anew/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/tomnomnom/anew/releases/download/${tag}/anew-linux-amd64-${version}.tgz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/tomnomnom/anew/releases/download/${tag}/anew-darwin-amd64-${version}.tgz",
                        },
                        windows = {
                            x86_64 = "https://github.com/tomnomnom/anew/releases/download/${tag}/anew-windows-amd64-${version}.zip",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            ["latest"] = { ref = "0.1.1" },
            ["0.1.1"] = {
                x86_64 = {
                    url = "https://github.com/tomnomnom/anew/releases/download/v0.1.1/anew-linux-amd64-0.1.1.tgz",
                    sha256 = "149527b1b79550bbbd3d7768568cb981db78787ee24b5da454e9cc42e9166032",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "0.1.1" },
            ["0.1.1"] = {
                x86_64 = {
                    url = "https://github.com/tomnomnom/anew/releases/download/v0.1.1/anew-darwin-amd64-0.1.1.tgz",
                    sha256 = "cdeb194ed5ce0df67f61b92446abea0246f84ec90c603d42e1e46c7874887a8c",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "0.1.1" },
            ["0.1.1"] = {
                x86_64 = {
                    url = "https://github.com/tomnomnom/anew/releases/download/v0.1.1/anew-windows-amd64-0.1.1.zip",
                    sha256 = "37cfce1d822177c353911b2d710656c87dd710b5c11c9c6adb06d740e0cb789c",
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

local function binary_name()
    local archive = tostring(pkginfo.install_file() or "")
    if archive:match("%.zip$") then
        return "anew.exe"
    end
    return "anew"
end

function installed()
    local dir = pkginfo.install_dir()
    return os.isfile(dir .. "/anew") or os.isfile(dir .. "/anew.exe")
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then
        error("anew: install_file is empty")
    end

    local dir = pkginfo.install_dir()
    local normalized = archive:gsub("\\", "/")
    local parent = normalized:match("^(.*)/[^/]+$") or "."
    local exe = binary_name()

    os.tryrm(dir)
    if exe == "anew.exe" then
        if os.isfile(parent .. "/" .. exe) then
            fs.mkdir_p(dir)
            os.mv(parent .. "/" .. exe, dir .. "/" .. exe)
        else
            -- The official Windows archive is a flat zip; payload handles the
            -- Windows system tar selection and validates the extracted file.
            payload.unpack{}
        end
    else
        fs.mkdir_p(dir)
        if os.isfile(archive) then
            system.exec(string.format([[tar -xzf "%s" -C "%s"]], normalized, dir))
        elseif os.isfile(parent .. "/anew") then
            os.mv(parent .. "/anew", dir .. "/anew")
        else
            error("anew: neither release archive nor extracted binary exists")
        end
        if os.isfile(dir .. "/anew") then
            system.exec(string.format([[chmod +x "%s/anew"]], dir))
        end
    end

    payload.require({exe})
    return true
end

function config()
    xvm.add(package.name, { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove(package.name)
    return true
end
