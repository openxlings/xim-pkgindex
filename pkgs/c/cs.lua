package = {
    spec = "2",
    name = "cs",
    description = "Structurally aware, relevance-ranked code search",
    homepage = "https://github.com/boyter/cs",
    repo = "https://github.com/boyter/cs",
    docs = "https://github.com/boyter/cs#readme",
    authors = {"Ben Boyter"},
    licenses = {"MIT"},

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "developer-tools"},
    keywords = {"code-search", "search", "source-code"},
    programs = {"cs"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/boyter/cs/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/boyter/cs/releases/download/${tag}/cs_Linux_x86_64.tar.gz",
                            aarch64 = "https://github.com/boyter/cs/releases/download/${tag}/cs_Linux_arm64.tar.gz",
                        },
                        macosx = {
                            x86_64 = "https://github.com/boyter/cs/releases/download/${tag}/cs_Darwin_x86_64.tar.gz",
                            aarch64 = "https://github.com/boyter/cs/releases/download/${tag}/cs_Darwin_arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/boyter/cs/releases/download/${tag}/cs_Windows_x86_64.zip",
                            aarch64 = "https://github.com/boyter/cs/releases/download/${tag}/cs_Windows_arm64.zip",
                        },
                    },
                    required = true,
                },
            },
        },
    },

    xpm = {
        linux = {
            ["latest"] = { ref = "3.2.0" },
            ["3.2.0"] = {
                x86_64 = {
                    url = "https://github.com/boyter/cs/releases/download/v3.2.0/cs_Linux_x86_64.tar.gz",
                    sha256 = "fcb8ae293b5c1b8ae580089c7cdd7ba6fbfd959ea7922a40016bfe1ea76dbca6",
                },
                aarch64 = {
                    url = "https://github.com/boyter/cs/releases/download/v3.2.0/cs_Linux_arm64.tar.gz",
                    sha256 = "868b50deb75536805a5fc1a108b755786780addb84ebe5a8d8829680208807a8",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "3.2.0" },
            ["3.2.0"] = {
                x86_64 = {
                    url = "https://github.com/boyter/cs/releases/download/v3.2.0/cs_Darwin_x86_64.tar.gz",
                    sha256 = "76f0217df4255eab900a2b38366f681e9ba9cf3e1ca5bde60bec043088bdd16f",
                },
                aarch64 = {
                    url = "https://github.com/boyter/cs/releases/download/v3.2.0/cs_Darwin_arm64.tar.gz",
                    sha256 = "603ac029062572941ed75540be7aad89a3009aab0057f3ef87c6ba220dbf8aa2",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "3.2.0" },
            ["3.2.0"] = {
                x86_64 = {
                    url = "https://github.com/boyter/cs/releases/download/v3.2.0/cs_Windows_x86_64.zip",
                    sha256 = "930c5f2eb7d83071bd055d1ed623e9bc59b55ef653fb32439759668732464daf",
                },
                aarch64 = {
                    url = "https://github.com/boyter/cs/releases/download/v3.2.0/cs_Windows_arm64.zip",
                    sha256 = "c4cab48a027d327056443a889410dbe95d03b6242b97cfaa24717e2c0c28675a",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function binary_name()
    return is_host("windows") and "cs.exe" or "cs"
end

function installed()
    return os.isfile(path.join(pkginfo.install_dir(), binary_name()))
end

function install()
    if is_host("windows") then
        payload.unpack()
        payload.require({"cs.exe"})
    else
        local extracted = tostring(pkginfo.install_file()):gsub("%.tar%.gz$", "")
        os.tryrm(pkginfo.install_dir())
        os.mkdir(pkginfo.install_dir())
        os.mv(path.join(extracted, "cs"), path.join(pkginfo.install_dir(), "cs"))
        os.tryrm(extracted)
        payload.require({"cs"})
    end
    return true
end

function config()
    xvm.add("cs", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("cs")
    return true
end
