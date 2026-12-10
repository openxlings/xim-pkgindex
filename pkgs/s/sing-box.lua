package = {
    spec = "1",

    name = "sing-box",
    description = "The universal proxy platform",
    homepage = "https://sing-box.sagernet.org/",
    maintainers = {"SagerNet"},
    licenses = {"GPL-3.0-or-later"},
    repo = "https://github.com/SagerNet/sing-box",
    -- update only: GitCode rejects an xlings-res/sing-box repo under its
    -- content policy, so the two-forge mirror cannot complete. sing-box still
    -- auto-updates via url_template + latest.ref.
    ci = {  },
    docs = "https://sing-box.sagernet.org/",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"proxy", "network"},
    keywords = {"proxy", "vpn", "shadowsocks", "vmess", "trojan", "vless"},

    programs = {"sing-box"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/SagerNet/sing-box/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/SagerNet/sing-box/releases/download/v${version}/sing-box-${version}-linux-amd64.tar.gz",
                            aarch64 = "https://github.com/SagerNet/sing-box/releases/download/v${version}/sing-box-${version}-linux-arm64.tar.gz",
                        },
                        macosx = "https://github.com/SagerNet/sing-box/releases/download/v${version}/sing-box-${version}-darwin-arm64.tar.gz",
                        windows = "https://github.com/SagerNet/sing-box/releases/download/v${version}/sing-box-${version}-windows-amd64.zip",
                    },
                    required = true,
                },
            },
        },
    },

    xpm = {
        linux = {

            ["latest"] = { ref = "1.14.8" },
            ["1.13.20"] = {
                x86_64 = {
                    url = "https://github.com/SagerNet/sing-box/releases/download/v1.13.20/sing-box-1.13.20-linux-amd64.tar.gz",
                    sha256 = "646bc01bf128c32a12eb50d8690e387bba7504da7b1d65c704bd53916e38595a",
                },
                aarch64 = {
                    url = "https://github.com/SagerNet/sing-box/releases/download/v1.13.20/sing-box-1.13.20-linux-arm64.tar.gz",
                    sha256 = "7f8187b1d1d30258cd4fa70892eaa232649f8f28b294078eeac719579e14cf42",
                },
                revision = 1,
            },
            ["1.13.11"] = {
                x86_64 = {
                    url = "https://github.com/SagerNet/sing-box/releases/download/v1.13.11/sing-box-1.13.11-linux-amd64.tar.gz",
                    sha256 = "10ff037632165ca4f6472a0ec21393280ef5a33677e05bcde7fbcf6f9737637b",
                },
                aarch64 = {
                    url = "https://github.com/SagerNet/sing-box/releases/download/v1.13.11/sing-box-1.13.11-linux-arm64.tar.gz",
                    sha256 = "6e024ee9d938fde8e05c553cf29c10f02012dba1c4bdbca6aa548653b3ac88e4",
                },
                revision = 1,
            },
            ["1.14.4"] = {
                x86_64 = {
                    url = "https://github.com/SagerNet/sing-box/releases/download/v1.14.4/sing-box-1.14.4-linux-amd64.tar.gz",
                    sha256 = "699a1b510aa4396b2176d32d1181920399ebf1e267835da6f3b598d0f7c24968",
                },
                aarch64 = {
                    url = "https://github.com/SagerNet/sing-box/releases/download/v1.14.4/sing-box-1.14.4-linux-arm64.tar.gz",
                    sha256 = "436441f76ee2f7fe21b5b2d426d3cb261a480455a704865789ad533e4273ec26",
                },
                revision = 1,
            },
            ["1.14.6"] = {
                x86_64 = {
                    url = "https://github.com/SagerNet/sing-box/releases/download/v1.14.6/sing-box-1.14.6-linux-amd64.tar.gz",
                    sha256 = "273e16c1c7881bee94d71e2e38f5bbb5e14971995fd8dd4e145394bf6d23311b",
                },
                aarch64 = {
                    url = "https://github.com/SagerNet/sing-box/releases/download/v1.14.6/sing-box-1.14.6-linux-arm64.tar.gz",
                    sha256 = "7c38264607307de3d2d715f231833b329d84720da4cfd820400ff7ec7ca0d5ea",
                },
                revision = 1,
            },
            ["1.14.8"] = {
                x86_64 = {
                    url = "https://github.com/SagerNet/sing-box/releases/download/v1.14.8/sing-box-1.14.8-linux-amd64.tar.gz",
                    sha256 = "6e8f1df4be5a483351e55a2e6ab24e21b7a2c804d2d787a7899c7a969ee9f9b7",
                },
                aarch64 = {
                    url = "https://github.com/SagerNet/sing-box/releases/download/v1.14.8/sing-box-1.14.8-linux-arm64.tar.gz",
                    sha256 = "26f6c5b2d0b5aa6d7397e55dfe594bdcd4cdb2a40e196bbe01c2acacd111fd70",
                },
            },
        },
        macosx = {

            ["latest"] = { ref = "1.14.8" },
            ["1.13.20"] = {
                url = "https://github.com/SagerNet/sing-box/releases/download/v1.13.20/sing-box-1.13.20-darwin-arm64.tar.gz",
                sha256 = "a5814443f27f14a95ac213d44cc7881540e5d49fa0994981f44a892563346a34",
            },
            ["1.13.11"] = {
                url = "https://github.com/SagerNet/sing-box/releases/download/v1.13.11/sing-box-1.13.11-darwin-arm64.tar.gz",
                sha256 = "8fbeffbd6b737d0d3416428a126cce11002e60c89a006e42f1fbf6906802000b",
            },
            ["1.14.4"] = {
                url = "https://github.com/SagerNet/sing-box/releases/download/v1.14.4/sing-box-1.14.4-darwin-arm64.tar.gz",
                sha256 = "0d8c7f5ed5d587b0f1a5e9772a708ec3bfa4ac4c9329604b01d8d9c2ba406838",
            },
            ["1.14.6"] = {
                url = "https://github.com/SagerNet/sing-box/releases/download/v1.14.6/sing-box-1.14.6-darwin-arm64.tar.gz",
                sha256 = "86846438c4e4f1ae15dacf3567fe8cedbc33381162d0a474d921755683aa8174",
            },
            ["1.14.8"] = {
                url = "https://github.com/SagerNet/sing-box/releases/download/v1.14.8/sing-box-1.14.8-darwin-arm64.tar.gz",
                sha256 = "89026ec3dc441b8d0c78f2ca80c7d01629e89b389324eec21d1273902ce564f6",
            },
        },
        windows = {

            ["latest"] = { ref = "1.14.8" },
            ["1.13.20"] = {
                url = "https://github.com/SagerNet/sing-box/releases/download/v1.13.20/sing-box-1.13.20-windows-amd64.zip",
                sha256 = "f2eb3d17bd183d143ef764c8f08c5625a93e628ec4eced24276ed6e9210fb296",
            },
            ["1.13.11"] = {
                url = "https://github.com/SagerNet/sing-box/releases/download/v1.13.11/sing-box-1.13.11-windows-amd64.zip",
                sha256 = "30ecceaebb659195aa67d0a9a398c75c42fb263e079f5499a5f1dcecfa138507",
            },
            ["1.14.4"] = {
                url = "https://github.com/SagerNet/sing-box/releases/download/v1.14.4/sing-box-1.14.4-windows-amd64.zip",
                sha256 = "99185d75d314a07dbba4a130c8ad986cbeb629a07927975636b341ca61f991df",
            },
            ["1.14.6"] = {
                url = "https://github.com/SagerNet/sing-box/releases/download/v1.14.6/sing-box-1.14.6-windows-amd64.zip",
                sha256 = "c298c9c295d320ac838aa284a36121cd6f1450feb6768b56fa4ed59f0d24517b",
            },
            ["1.14.8"] = {
                url = "https://github.com/SagerNet/sing-box/releases/download/v1.14.8/sing-box-1.14.8-windows-amd64.zip",
                sha256 = "2d92eebbfe43cba7830eabac506309a97bf7ba6b2e8ba54543dc49baf3fb84f6",
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")

-- Each archive extracts into `sing-box-<ver>-<os>-<arch>/` containing
-- the `sing-box` (or `sing-box.exe`) binary plus LICENSE and, on
-- linux/windows, a libcronet shared library used at runtime by the
-- `with_cronet` build tag. We pull just the binary out for the bindir;
-- libcronet is dynamically loaded only when the user enables that
-- feature, which the bundled binary does not (it is built without
-- with_cronet — see release notes), so leaving it behind is safe.
function install()
    os.tryrm(pkginfo.install_dir())
    os.mkdir(pkginfo.install_dir())

    local extracted = pkginfo.install_file()
        :replace(".tar.gz", "")
        :replace(".zip", "")
    local exe = is_host("windows") and "sing-box.exe" or "sing-box"
    os.mv(path.join(extracted, exe), path.join(pkginfo.install_dir(), exe))
    os.tryrm(extracted)
    return true
end

function config()
    xvm.add("sing-box", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("sing-box")
    return true
end
