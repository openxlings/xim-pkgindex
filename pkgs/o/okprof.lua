-- Written by `mcpp emit xpkg --package` from the four okprof-<version>-<os>-<arch>.zip
-- that openkal-image's `release binaries` workflow attaches to its release
-- (each `mcpp pack` of the tool over openkal-platform's hosted arrangement:
-- static on Linux, no SDK on macOS, no MSVC run-time on Windows), with the
-- index's own parts added: description, authors, license, the CN mirror.
--
-- GLOBAL is the upstream release; CN is the same bytes at
-- gitcode.com/xlings-res/okprof (uploaded with `gtc release upload` and verified
-- by download), so one sha256 serves both. A POSIX package holds the program
-- under bin/ (the root's `okprof` is a convenience script); a Windows one holds
-- okprof.exe at its root -- hence the per-system bindir in config().
package = {
    spec = "2",
    name = "okprof",
    description = "Record and report openkal image performance: calls, phases, samples, page touches, traces and folded stacks",

    authors = {"mcpplibs"},
    maintainers = {"https://github.com/mcpplibs/openkal-image/graphs/contributors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/mcpplibs/openkal-image",
    docs = "https://github.com/mcpplibs/openkal-image#readme",
    homepage = "https://github.com/mcpplibs/openkal-image",
    type = "package",
    status = "dev", -- 0.x: the ok-image format and its tools are pre-1.0
    categories = {"openkal", "runtime", "tools"},
    keywords = {"openkal", "profiler", "ok-image", "trace", "samples"},
    archs = {"aarch64", "x86_64"},
    programs = {"okprof"},
    xvm_enable = true,
    platform_versions_diverge = true,   -- the images begin with 0.10.10
    -- 0.5.0 selects the immutable jit1 asset revision. Its package version is
    -- unchanged; the runner retains debugger registration symbols when packed.
    xpm = {
        -- The images of both architectures, for a system that starts images itself; another one has its own program.
        openkal = {
            deps = { runner = "xim:okrun@>=0.10.0" },
            ["latest"] = { ref = "0.10.15" },
            ["0.10.15"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.15/okprof-0.10.15-openkal.zip",
                    CN = "https://gitcode.com/xlings-res/okprof/releases/download/0.10.15/okprof-0.10.15-openkal.zip",
                },
                sha256 = {
                    ["aarch64"] = "91a53de8dab51e22626d16dbd453a3ef94708bec6afba7d1f3f7232f4a305ccb",
                    ["x86_64"] = "91a53de8dab51e22626d16dbd453a3ef94708bec6afba7d1f3f7232f4a305ccb",
                },
            },
            ["0.10.14"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.14/okprof-0.10.14-openkal.zip",
                    CN = "https://gitcode.com/xlings-res/okprof/releases/download/0.10.14/okprof-0.10.14-openkal.zip",
                },
                sha256 = {
                    ["aarch64"] = "4ee2e4b8bdd60ff6d1de59d58775226b67a9b5aed16f315e8435c8a3ce22859a",
                    ["x86_64"] = "4ee2e4b8bdd60ff6d1de59d58775226b67a9b5aed16f315e8435c8a3ce22859a",
                },
            },
            ["0.10.13"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.13/okprof-0.10.13-openkal.zip",
                    CN = "https://gitcode.com/xlings-res/okprof/releases/download/0.10.13/okprof-0.10.13-openkal.zip",
                },
                sha256 = {
                    ["aarch64"] = "b2b196b1b24b51f203643cae5712627a7a85325418d7466b377182482a02cfd4",
                    ["x86_64"] = "b2b196b1b24b51f203643cae5712627a7a85325418d7466b377182482a02cfd4",
                },
            },
            ["0.10.10"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.10/okprof-0.10.10-openkal.zip",
                    CN = "https://gitcode.com/xlings-res/okprof/releases/download/0.10.10/okprof-0.10.10-openkal.zip",
                },
                sha256 = {
                    ["aarch64"] = "b3087b48e52e39a60c33d44bbc7a98e233d956ff2f89b82dbefaf1fd7513eec5",
                    ["x86_64"] = "b3087b48e52e39a60c33d44bbc7a98e233d956ff2f89b82dbefaf1fd7513eec5",
                },
            },
        },
        linux = {
            source = {
                GLOBAL = "https://github.com/mcpplibs/openkal-image/releases/download/${version}/okprof-${version}-linux-${arch}.zip",
                CN = "https://gitcode.com/xlings-res/okprof/releases/download/${version}/okprof-${version}-linux-${arch}.zip",
            },
            ["latest"] = { ref = "0.10.15" },
            ["0.10.15"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.15/okprof-0.10.15-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okprof/releases/download/0.10.15/okprof-0.10.15-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "d750591f0ffb3f440749d462ba8adbcbf8a14819d025ca0bbb07da0efb31a0df",
                    ["x86_64"] = "a0fa6676e61757960bf251ebaa6cd9323ce8b7c026e09109c0f15268503e82b0",
                },
            },
            ["0.10.14"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.14/okprof-0.10.14-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okprof/releases/download/0.10.14/okprof-0.10.14-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "276603efbff82177994069bd4060856c1fc5f12ad2fbae50917b9e3fd749a1a4",
                    ["x86_64"] = "5f4bb62a5e31f834c4e780a1aa5100a5f7f281a68aecb3557d4800ed31143cb9",
                },
            },
            ["0.10.13"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.13/okprof-0.10.13-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okprof/releases/download/0.10.13/okprof-0.10.13-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "c61bca79cb920dec16943f363443ce37486df28f7839f214f387aef8f2aa495d",
                    ["x86_64"] = "b2d19315cf179b6523b475bc50e8b56aa882b03fb823d36bd558435e472ec1b4",
                },
            },
            ["0.10.10"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.10/okprof-0.10.10-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okprof/releases/download/0.10.10/okprof-0.10.10-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "cf064db6bc9f0a3f2574c9cacf748fcaf1401eb696943622113d43fc10675c19",
                    ["x86_64"] = "b66be5740f1e8901502609e9b9e596b8f23f567860ae6ba1dc00b0c19b78aa42",
                },
            },
            ["0.5.0"] = {
                url = {
                    GLOBAL = "https://github.com/mcpplibs/openkal-image/releases/download/0.5.0/okprof-0.5.0-jit1-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okprof/releases/download/0.5.0/okprof-0.5.0-jit1-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "f8557eca1716527ba600b37f59c2afccb61fb25cc86e57a9fca9bc006f4a2bc5",
                    ["x86_64"] = "37fc6d9e0c0344be1bb804568318cffa5d20bce123b9ee2c952656a30c86e990",
                },
            },
            ["0.4.4"] = {
                sha256 = {
                    ["aarch64"] = "d41b50d91b69c3618f4862f826fcfbac38bbb89e0e89c6e8a5d9c73571bf9721",
                    ["x86_64"] = "4489e0e4cedaa61867920bc3b4d63ab0fe498b3fe673fa93101e44e2532d7d53",
                },
            },
            ["0.4.3"] = {
                sha256 = {
                    ["aarch64"] = "367d4cb6b82da800c8261afe427de04871f32a17b2bb49714619e3430c17b731",
                    ["x86_64"] = "da416be43cf3ad4e26547412b979a1a8461b30ca3c67492280db6292e12623fa",
                },
            },
            ["0.4.2"] = {
                sha256 = {
                    ["aarch64"] = "0d77118726b416f3649538529e749626a64d0edd0493f47bc83d25c14e01e7e3",
                    ["x86_64"] = "0be3abb7e757c2f5605c0f1949c8bc0808367e5d4a43a54506d9d037135e5892",
                },
            },
        },
        macosx = {
            source = {
                GLOBAL = "https://github.com/mcpplibs/openkal-image/releases/download/${version}/okprof-${version}-macos-${arch}.zip",
                CN = "https://gitcode.com/xlings-res/okprof/releases/download/${version}/okprof-${version}-macos-${arch}.zip",
            },
            ["latest"] = { ref = "0.10.15" },
            ["0.10.15"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.15/okprof-0.10.15-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okprof/releases/download/0.10.15/okprof-0.10.15-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "475f01a6b653222d6a2dcabf4e7f455343a124e7355627019cee54ee2418a004",
                },
            },
            ["0.10.14"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.14/okprof-0.10.14-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okprof/releases/download/0.10.14/okprof-0.10.14-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "a71da4229d4532d7680b5e0b7877e79f0ebce3c91f71f171270f9671f005a26d",
                },
            },
            ["0.10.13"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.13/okprof-0.10.13-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okprof/releases/download/0.10.13/okprof-0.10.13-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "fe2221c8c5d749ec6dad87d7ac35023b89b1bcf290c1ea189080ef98de8746b8",
                },
            },
            ["0.10.10"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.10/okprof-0.10.10-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okprof/releases/download/0.10.10/okprof-0.10.10-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "d26954654fd72714f178851a69debd4015ceac7a46cb0b5b520d091d31d7099d",
                },
            },
            ["0.5.0"] = {
                url = {
                    GLOBAL = "https://github.com/mcpplibs/openkal-image/releases/download/0.5.0/okprof-0.5.0-jit1-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okprof/releases/download/0.5.0/okprof-0.5.0-jit1-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "3919d20de41bafb7cec4a2af16bd7ff80c32962b3df585663df0b0ff7d30b076",
                },
            },
            ["0.4.4"] = {
                sha256 = {
                    ["aarch64"] = "0bfc6ef381dd4000d9d525218afbf2e23aee804ea2386d96dbd100aa3ed92fac",
                },
            },
            ["0.4.3"] = {
                sha256 = {
                    ["aarch64"] = "84dfb64183718c34e5b7764daefe4972dc5a58831f4792a0c37407edba721f18",
                },
            },
            ["0.4.2"] = {
                sha256 = {
                    ["aarch64"] = "77451b7457c6ef57b8fd23511f6995f9a996c427043cc9525b4ad57bdef50267",
                },
            },
        },
        windows = {
            source = {
                GLOBAL = "https://github.com/mcpplibs/openkal-image/releases/download/${version}/okprof-${version}-windows-${arch}.zip",
                CN = "https://gitcode.com/xlings-res/okprof/releases/download/${version}/okprof-${version}-windows-${arch}.zip",
            },
            ["latest"] = { ref = "0.10.15" },
            ["0.10.15"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.15/okprof-0.10.15-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okprof/releases/download/0.10.15/okprof-0.10.15-windows-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "192c36da6522bda8abd229b4c0daf199b479e5cdb811fc7619855d0a3380395f",
                    ["x86_64"] = "ed7ae7d8a408286dbb2375c7d13a6a069d5419a00f9106a6ea9134e321258079",
                },
            },
            ["0.10.14"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.14/okprof-0.10.14-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okprof/releases/download/0.10.14/okprof-0.10.14-windows-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "df3c911ae6d946e9fd1cc3a1647055714c0ef2f4f81afc875cc94d34ca006e51",
                    ["x86_64"] = "8fc50a72bfb50032a3a565b3ab79ab6196a396d719ab51a52ffe9c7f6c88ca2c",
                },
            },
            ["0.10.13"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.13/okprof-0.10.13-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okprof/releases/download/0.10.13/okprof-0.10.13-windows-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "fe2a09da5c2b0cad87a0a164273b94307f16e62c3bae8bce848224ba4621982c",
                    ["x86_64"] = "f78515415977d6f41ce15a69cd0798a6f9891571a6a48d1f782a8dcfc4d03bf6",
                },
            },
            ["0.10.10"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.10/okprof-0.10.10-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okprof/releases/download/0.10.10/okprof-0.10.10-windows-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "1f62c8d63e3baf657c1f04a94313bd3644e5f9ed03b397bbb27a3360bbe526fa",
                    ["x86_64"] = "a630682030e68841588fa9f82198ef9d6af343020f7ddb7b84d0d68d94d3f47f",
                },
            },
            ["0.5.0"] = {
                url = {
                    GLOBAL = "https://github.com/mcpplibs/openkal-image/releases/download/0.5.0/okprof-0.5.0-jit1-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okprof/releases/download/0.5.0/okprof-0.5.0-jit1-windows-${arch}.zip",
                },
                sha256 = {
                    ["x86_64"] = "545633dfa5d0815dacaab45efe318dc4596b50fbb621a75d545857485f68ce04",
                },
            },
            ["0.4.4"] = {
                sha256 = {
                    ["x86_64"] = "de47049762d9e979cb8e65aa9560eec0e9c82e3e2d59ace7606ca4e0ad1331f9",
                },
            },
            ["0.4.3"] = {
                sha256 = {
                    ["x86_64"] = "02ff0ed4ffbd5a6d0c953518ded703cea0778a0c9254abe826c43b90a61545b0",
                },
            },
            ["0.4.2"] = {
                sha256 = {
                    ["x86_64"] = "119e7f5ddf3dd8f696c7bb8d65a4e3b00fd0f74e47412a546c1121e12699f5d8",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")

function install()
    -- The archive's one top-level directory is the package; it is named
    -- after the archive, which xim unpacks beside it.
    local top = pkginfo.install_file()
    for _, ext in ipairs({ ".zip" }) do
        if top:sub(-#ext) == ext then top = top:sub(1, #top - #ext) break end
    end
    if not os.isdir(top) then return false end
    os.tryrm(pkginfo.install_dir())
    os.mv(top, pkginfo.install_dir())
    return os.isdir(pkginfo.install_dir())
end

function config()
    if pkginfo.platform() == "openkal" then
        xvm.add("okprof", { file = "lib/" .. os.arch() .. "/okprof.oke", format = "ok" })
        return true
    end
    local bindir = { linux = "bin", macosx = "bin", windows = "." }
    local opts = { bindir = path.join(pkginfo.install_dir(), bindir[os.host()]) }
    xvm.add("okprof", opts)
    return true
end

function uninstall()
    xvm.remove("okprof")
    return true
end
