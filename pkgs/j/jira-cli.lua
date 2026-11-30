package = {
    spec = "2",

    name = "jira-cli",
    description = "Interactive command-line client for Jira",
    homepage = "https://github.com/ankitpokhrel/jira-cli",
    repo = "https://github.com/ankitpokhrel/jira-cli",
    docs = "https://github.com/ankitpokhrel/jira-cli#readme",
    licenses = {"MIT"},
    maintainers = {"ankitpokhrel"},

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "jira"},
    keywords = {"jira", "issue-tracker", "cli"},
    programs = {"jira"},
    xvm_enable = true,

    xpm = {
        linux = {
            ["latest"] = { ref = "1.7.0" },
            ["1.7.0"] = {
                x86_64 = {
                    url = "https://github.com/ankitpokhrel/jira-cli/releases/download/v1.7.0/jira_1.7.0_linux_x86_64.tar.gz",
                    sha256 = "b5e0ba4804f3f11f92c483d9a6ea9ebccec1c735cd2e12b0440cab9d7afd626a",
                },
                aarch64 = {
                    url = "https://github.com/ankitpokhrel/jira-cli/releases/download/v1.7.0/jira_1.7.0_linux_arm64.tar.gz",
                    sha256 = "80aa3cc02790892b29e1580a8e49eb49a6550815b362c5ef8c05aea1dee73a95",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "1.7.0" },
            ["1.7.0"] = {
                x86_64 = {
                    url = "https://github.com/ankitpokhrel/jira-cli/releases/download/v1.7.0/jira_1.7.0_macOS_x86_64.tar.gz",
                    sha256 = "c2cb2f6b440522ec73439ec9a10f4a194b78e4c409341d18da3f91dfef59d090",
                },
                aarch64 = {
                    url = "https://github.com/ankitpokhrel/jira-cli/releases/download/v1.7.0/jira_1.7.0_macOS_arm64.tar.gz",
                    sha256 = "f9c75d1b242a4cbd78fc49c00c9854c3856f1bd421bdf196c567b3bb71ccf527",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "1.7.0" },
            ["1.7.0"] = {
                x86_64 = {
                    url = "https://github.com/ankitpokhrel/jira-cli/releases/download/v1.7.0/jira_1.7.0_windows_x86_64.zip",
                    sha256 = "84b205a187ff498533088a8077a294e4245323a66b33f2d963430d27323923a2",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function executable_files(archive)
    if tostring(archive):match("%.zip$") then
        return {"bin/jira.exe"}
    end
    return {"bin/jira"}
end

function installed()
    local install_dir = pkginfo.install_dir()
    return os.isfile(install_dir .. "/bin/jira")
        or os.isfile(install_dir .. "/bin/jira.exe")
end

function install()
    local version = pkginfo.version()
    payload.unpack({
        extracted = {
            "jira_" .. version .. "_linux_x86_64",
            "jira_" .. version .. "_linux_arm64",
            "jira_" .. version .. "_macOS_x86_64",
            "jira_" .. version .. "_macOS_arm64",
        },
    })
    payload.require(executable_files(pkginfo.install_file()))
    return true
end

function config()
    xvm.add("jira", { bindir = pkginfo.install_dir() .. "/bin" })
    return true
end

function uninstall()
    xvm.remove("jira")
    return true
end
