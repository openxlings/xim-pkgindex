-- Official portable archives contain arduino-cli[.exe] and LICENSE.txt at root.
-- Installation does not initialize Arduino configuration or download board cores.
package = {
    spec = "2",
    name = "arduino-cli",
    description = "Command-line tools for managing Arduino boards, sketches, and libraries",
    homepage = "https://arduino.github.io/arduino-cli/",
    authors = {"Arduino"},
    maintainers = {"Arduino"},
    licenses = {"GPL-3.0"},
    repo = "https://github.com/arduino/arduino-cli",
    docs = "https://arduino.github.io/arduino-cli/latest/",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"development", "embedded", "tools"},
    keywords = {"arduino", "microcontroller", "sketch", "cli"},
    programs = {"arduino-cli"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/arduino/arduino-cli/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/arduino/arduino-cli/releases/download/${tag}/arduino-cli_${version}_Linux_64bit.tar.gz",
                        aarch64 = "https://github.com/arduino/arduino-cli/releases/download/${tag}/arduino-cli_${version}_Linux_ARM64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/arduino/arduino-cli/releases/download/${tag}/arduino-cli_${version}_macOS_64bit.tar.gz",
                        aarch64 = "https://github.com/arduino/arduino-cli/releases/download/${tag}/arduino-cli_${version}_macOS_ARM64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/arduino/arduino-cli/releases/download/${tag}/arduino-cli_${version}_Windows_64bit.zip",
                        aarch64 = "https://github.com/arduino/arduino-cli/releases/download/${tag}/arduino-cli_${version}_Windows_ARM64.zip",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/arduino/arduino-cli/releases/download/v${version}/arduino-cli_${version}_Linux_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.6.0" },
            ["1.6.0"] = {
                arch_alias = { x86_64 = "64bit", aarch64 = "ARM64" },
                sha256 = {
                    x86_64 = "321ee249f44c78053234fec0f36101092bc6021bf24939e15e0cc2449c5ed250",
                    aarch64 = "2ed4e1436bb3be1265966af8eba95dd25e28f3a9f92d0a58d371ed14dbaf550f",
                },
            },
        },
        macosx = {
            source = "https://github.com/arduino/arduino-cli/releases/download/v${version}/arduino-cli_${version}_macOS_${arch_alias}.tar.gz",
            ["latest"] = { ref = "1.6.0" },
            ["1.6.0"] = {
                arch_alias = { x86_64 = "64bit", aarch64 = "ARM64" },
                sha256 = {
                    x86_64 = "af6a30cf5f57cc076b45fe55c6fd389440156f70706e7f8d3302a11a9fe32913",
                    aarch64 = "dc70f037fcbc8e7add892282bed5bab5eac317ff00bf0dd2f21e4a8e1d338a1c",
                },
            },
        },
        windows = {
            source = "https://github.com/arduino/arduino-cli/releases/download/v${version}/arduino-cli_${version}_Windows_${arch_alias}.zip",
            ["latest"] = { ref = "1.6.0" },
            ["1.6.0"] = {
                arch_alias = { x86_64 = "64bit", aarch64 = "ARM64" },
                sha256 = {
                    x86_64 = "2769b9b282ce597db9679d8ec14d726d57004ca4205ef4d7a795bf36b6cdc9d8",
                    aarch64 = "ac31be09fcb5ca34af5450ba5a3106ea23394561d6a187cb9f4074756d18b0c6",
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
    return payload.present({ "arduino-cli", "LICENSE.txt" })
        or payload.present({ "arduino-cli.exe", "LICENSE.txt" })
end

function install()
    local archive = pkginfo.install_file()
    local windows = archive:match("%.zip$") ~= nil
    local exe = windows and "arduino-cli.exe" or "arduino-cli"
    if windows then
        payload.unpack{}
    else
        os.tryrm(pkginfo.install_dir())
        fs.mkdir_p(pkginfo.install_dir())
        system.exec(string.format('tar -xzf "%s" -C "%s"', archive, pkginfo.install_dir()))
    end
    payload.require({ exe, "LICENSE.txt" })
    return true
end

function config()
    xvm.add("arduino-cli", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("arduino-cli")
    return true
end
