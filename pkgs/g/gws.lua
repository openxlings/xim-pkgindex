-- Official v0.22.5 archives, verified against their upstream .sha256 sidecars.
-- Linux uses static musl binaries; upstream publishes no Windows aarch64 build.
package = {
    spec = "2",
    name = "gws",
    description = "Command-line access to Google Workspace APIs",
    homepage = "https://github.com/googleworkspace/cli",
    maintainers = {"googleworkspace"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/googleworkspace/cli",
    docs = "https://github.com/googleworkspace/cli#readme",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "tools"},
    keywords = {"google", "workspace", "drive", "gmail", "sheets"},
    programs = {"gws"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/googleworkspace/cli/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/googleworkspace/cli/releases/download/${tag}/google-workspace-cli-x86_64-unknown-linux-musl.tar.gz",
                        aarch64 = "https://github.com/googleworkspace/cli/releases/download/${tag}/google-workspace-cli-aarch64-unknown-linux-musl.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/googleworkspace/cli/releases/download/${tag}/google-workspace-cli-x86_64-apple-darwin.tar.gz",
                        aarch64 = "https://github.com/googleworkspace/cli/releases/download/${tag}/google-workspace-cli-aarch64-apple-darwin.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/googleworkspace/cli/releases/download/${tag}/google-workspace-cli-x86_64-pc-windows-msvc.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/googleworkspace/cli/releases/download/v${version}/google-workspace-cli-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "0.22.5" },
            ["0.22.5"] = {
                sha256 = {
                    x86_64 = "4db473dde4b1ab872e4ff35d769b0d4af1f1a6441a605e79d5cf8ada9c87e920",
                    aarch64 = "e700fe63524932b10ec2130b47ece90aa850e66005fe52ccfc4cf8767bf9919a",
                },
            },
        },
        macosx = {
            source = "https://github.com/googleworkspace/cli/releases/download/v${version}/google-workspace-cli-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "0.22.5" },
            ["0.22.5"] = {
                sha256 = {
                    x86_64 = "51f9bd731404d4bba26c36e2e30dd68c56dccd1f834c01252cb0b14d6a6544b2",
                    aarch64 = "1d2a9ffd5bc9b2c2c4b48630daf082fad13d9e57d741988a2c248eed562f7dac",
                },
            },
        },
        windows = {
            source = "https://github.com/googleworkspace/cli/releases/download/v${version}/google-workspace-cli-${arch}-pc-windows-msvc.zip",
            ["latest"] = { ref = "0.22.5" },
            ["0.22.5"] = {
                sha256 = {
                    x86_64 = "407705d695dc83d48b1c5f50d71b5aa64095bf6f17d5b439b2e9a373bbe67ec2",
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
    return { exe, "LICENSE", "README.md", "CHANGELOG.md" }
end

function installed()
    return payload.present(required_files("gws"))
        or payload.present(required_files("gws.exe"))
end

function install()
    local archive = tostring(pkginfo.install_file())
    local is_win = archive:match("%.zip$") ~= nil
    if is_win then
        payload.unpack{}
    else
        local dir = pkginfo.install_dir()
        os.tryrm(dir)
        fs.mkdir_p(dir)
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, dir))
    end
    payload.require(required_files(is_win and "gws.exe" or "gws"))
    return true
end

function config()
    xvm.add("gws", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("gws")
    return true
end
