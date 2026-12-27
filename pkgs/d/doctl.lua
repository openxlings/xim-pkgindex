-- doctl - The official command line interface for the DigitalOcean API.
--
-- Verified against digitalocean/doctl release v2.20.0 (SHA-256 checked against
-- upstream `doctl-2.20.0-checksums.sha256`):
--   linux/x86_64    doctl-2.20.0-linux-amd64.tar.gz   (static Go ELF, no DT_NEEDED)
--   linux/aarch64   doctl-2.20.0-linux-arm64.tar.gz
--   macosx/x86_64   doctl-2.20.0-darwin-amd64.tar.gz
--   macosx/aarch64  doctl-2.20.0-darwin-arm64.tar.gz
--   windows/x86_64  doctl-2.20.0-windows-amd64.zip
--   windows/aarch64 doctl-2.20.0-windows-arm64.zip
--
-- Upstream archives are flat at root (single `doctl` / `doctl.exe` binary).
-- `linux-386` and `windows-386` are outside `archs`.

package = {
    spec = "2",

    name = "doctl",
    namespace = "digitalocean",
    description = "Official command line interface for the DigitalOcean API",
    homepage = "https://docs.digitalocean.com/reference/doctl/",
    licenses = {"Apache-2.0"},
    repo = "https://github.com/digitalocean/doctl",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cloud", "cli", "tools"},
    keywords = {"doctl", "digitalocean", "cloud", "cli", "go"},

    programs = {"doctl"},
    xvm_enable = true,

    -- Verified upstream release assets; no CN mirror has been verified.
    extensions = {
        autoupdate = {
            source = "https://github.com/digitalocean/doctl/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/digitalocean/doctl/releases/download/${tag}/doctl-${version}-linux-amd64.tar.gz",
                            aarch64 = "https://github.com/digitalocean/doctl/releases/download/${tag}/doctl-${version}-linux-arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/digitalocean/doctl/releases/download/${tag}/doctl-${version}-darwin-amd64.tar.gz",
                            aarch64 = "https://github.com/digitalocean/doctl/releases/download/${tag}/doctl-${version}-darwin-arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/digitalocean/doctl/releases/download/${tag}/doctl-${version}-windows-amd64.zip",
                            aarch64 = "https://github.com/digitalocean/doctl/releases/download/${tag}/doctl-${version}-windows-arm64.zip",
                        },
                    },
                },
            },
        },
    },

    -- Linux amd64 binary is a fully static Go ELF (no DT_NEEDED / PT_INTERP).
    xpm = {
        linux = {
            source = {
                GLOBAL = "https://github.com/digitalocean/doctl/releases/download/v${version}/doctl-${version}-linux-${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "2.20.0" },
            ["2.20.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "02dead5a1aa0322ab2404530d8ec1288c37b95bf88376b27cfe5d0981143b415",
                    aarch64 = "08addff99fa25677b3ea5a88e08da3d67e8f2dfc690bd95997cb5f762b06d85d",
                },
            },
        },
        macosx = {
            source = {
                GLOBAL = "https://github.com/digitalocean/doctl/releases/download/v${version}/doctl-${version}-darwin-${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "2.20.0" },
            ["2.20.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "4807921d85710b14c71cb1717e17cfff50d3ac5a5d6dded4850f7aebc4522502",
                    aarch64 = "64b3e30daac9bf4ed04afe84d6ec6ed345349bb567baf9acd2319214304c002e",
                },
            },
        },
        windows = {
            source = {
                GLOBAL = "https://github.com/digitalocean/doctl/releases/download/v${version}/doctl-${version}-windows-${arch_alias}.zip",
            },
            ["latest"] = { ref = "2.20.0" },
            ["2.20.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "4922dab3a8ca7b2d30f426f576b077a88df6d7f44e62945a21b2903ddfb3d35f",
                    aarch64 = "8a1fd976729cccc42df804f7f031394dfd4e5ad18dc35f6b03764bae3db3be87",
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
    return payload.present({ "doctl" }) or payload.present({ "doctl.exe" })
end

function install()
    local archive = tostring(pkginfo.install_file() or "")
    if archive == "" then
        error("doctl: install_file is empty")
    end

    local dir = pkginfo.install_dir()
    local normalized = archive:gsub("\\", "/")
    local parent = normalized:match("^(.*)/[^/]+$") or "."
    local is_win = normalized:match("%.zip$") ~= nil
    local exe = is_win and "doctl.exe" or "doctl"

    os.tryrm(dir)
    fs.mkdir_p(dir)

    if is_win then
        if os.isfile(archive) then
            payload.unpack{}
        elseif os.isfile(parent .. "/" .. exe) then
            os.mv(parent .. "/" .. exe, dir .. "/" .. exe)
        else
            error("doctl: neither archive (" .. archive .. ") nor extracted binary exists")
        end
    else
        if os.isfile(archive) then
            system.exec(string.format([[tar -xzf "%s" -C "%s"]], normalized, dir))
        elseif os.isfile(parent .. "/" .. exe) then
            os.mv(parent .. "/" .. exe, dir .. "/" .. exe)
        else
            error("doctl: neither archive (" .. archive .. ") nor extracted binary exists")
        end
        if os.isfile(dir .. "/" .. exe) then
            system.exec(string.format([[chmod +x "%s"]], dir .. "/" .. exe))
        end
    end

    payload.require({ exe })
    return true
end

function config()
    xvm.add("doctl", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("doctl")
    return true
end
