package = {
    spec = "2",

    name = "oh-my-pi",
    description = "Coding agent with the IDE wired in",
    homepage = "https://omp.sh",
    repo = "https://github.com/can1357/oh-my-pi",
    docs = "https://github.com/can1357/oh-my-pi#readme",
    licenses = {"MIT"},
    -- Add each new upstream stable release by reviewed PR; keep older pins.

    -- The glibc release executable uses the host loader and libc (GLIBC_2.17);
    -- it has no bundled shared libraries or xim-provided runtime closure.
    -- Do not add xim:glibc: that would make elfpatch rewrite this Bun binary.
    -- The xvm-launched OMP disables startup update checks; an explicit
    -- `omp update` is still user-controlled and is not intercepted here.

    -- 19.3.0 carries a CN leg (gitcode.com/xlings-res/oh-my-pi), serving the
    -- same upstream bytes from the maintainers' mirror group; ci.mirror stays
    -- on so later releases keep flowing to xlings-res. autoupdate declares the
    -- CN target as `required = false`: candidates propose as soon as GLOBAL is
    -- ready, the optional GitCode assets are adopted automatically once they
    -- exist, and their absence never stalls a version. Every region named in a
    -- version entry must also be declared here (updater candidate gate).

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"ai", "cli", "tools"},
    keywords = {"oh-my-pi", "omp", "coding-agent"},

    programs = {"omp"},
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/can1357/oh-my-pi/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            x86_64 = "https://github.com/can1357/oh-my-pi/releases/download/v${version}/omp-linux-x64",
                            aarch64 = "https://github.com/can1357/oh-my-pi/releases/download/v${version}/omp-linux-arm64",
                        },
                        macosx = {
                            x86_64 = "https://github.com/can1357/oh-my-pi/releases/download/v${version}/omp-darwin-x64",
                            aarch64 = "https://github.com/can1357/oh-my-pi/releases/download/v${version}/omp-darwin-arm64",
                        },
                        windows = {
                            x86_64 = "https://github.com/can1357/oh-my-pi/releases/download/v${version}/omp-windows-x64.exe",
                            aarch64 = "https://github.com/can1357/oh-my-pi/releases/download/v${version}/omp-windows-arm64.exe",
                        },
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            x86_64 = "https://gitcode.com/xlings-res/oh-my-pi/releases/download/${version}/omp-linux-x64",
                            aarch64 = "https://gitcode.com/xlings-res/oh-my-pi/releases/download/${version}/omp-linux-arm64",
                        },
                        macosx = {
                            x86_64 = "https://gitcode.com/xlings-res/oh-my-pi/releases/download/${version}/omp-darwin-x64",
                            aarch64 = "https://gitcode.com/xlings-res/oh-my-pi/releases/download/${version}/omp-darwin-arm64",
                        },
                        windows = {
                            x86_64 = "https://gitcode.com/xlings-res/oh-my-pi/releases/download/${version}/omp-windows-x64.exe",
                            aarch64 = "https://gitcode.com/xlings-res/oh-my-pi/releases/download/${version}/omp-windows-arm64.exe",
                        },
                    },
                    required = false,
                },
            },
        },
    },

    xpm = {
        linux = {
            source = "https://github.com/can1357/oh-my-pi/releases/download/v${version}/omp-linux-${arch_alias}",
            ["latest"] = { ref = "19.3.0" },
            ["19.3.0"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/can1357/oh-my-pi/releases/download/v19.3.0/omp-linux-x64",
                        CN     = "https://gitcode.com/xlings-res/oh-my-pi/releases/download/19.3.0/omp-linux-x64",
                    },
                    sha256 = "426c08121237d300912ae86359bc3d5c56feb52e0b8b2159d7ec782468faed96",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/can1357/oh-my-pi/releases/download/v19.3.0/omp-linux-arm64",
                        CN     = "https://gitcode.com/xlings-res/oh-my-pi/releases/download/19.3.0/omp-linux-arm64",
                    },
                    sha256 = "4cd48a025a55673ea93d9d041697eed52d8805822a856b50b8e7d0261ed8a7a5",
                },
            },
            ["19.2.1"] = {
                x86_64 = {
                    url = "https://github.com/can1357/oh-my-pi/releases/download/v19.2.1/omp-linux-x64",
                    sha256 = "e8b937f9bf023baa147bdd300ad5421af0a6ef8b1f350c47a9a93d5fca94feca",
                },
                aarch64 = {
                    url = "https://github.com/can1357/oh-my-pi/releases/download/v19.2.1/omp-linux-arm64",
                    sha256 = "92d4cce4b14814f6b838aa86dcec6359f0cb089cbcc300e8463cbb5326991fe0",
                },
            },
            ["18.4.10"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e3f24c475d90b83acec05a26fd4499d2e6dffbf4ca3b0ee9e3e1bc1ab1a4e289",
                    aarch64 = "8f6b0b6547b149b7f538d44848e80502f5895663ca9cef6b14c7337be2f4f617",
                },
            },
            ["18.4.12"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "8178466631d09c2165c19c14c92ee7f4e3e68c5f41953e8815adfb1214a64999",
                    aarch64 = "7e9c91e9f34765abfd775b8f87c00bb82d5c14025d58770fe4213791452f3182",
                },
            },
            ["18.5.0"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "b8413e6e085a423c7a9b1d7bc025c2af794923b6b6c57330a309639b6176c8a1",
                    aarch64 = "1244860c58bb68a3a45390d4932e5c7983183ec8c12cb6848c1afd709de38a07",
                },
            },
            ["18.6.1"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "c92a6846d02984e84f07c6362d18add3783f528f494ffcf1e0f26e594f327463",
                    aarch64 = "cb7815330bb117877e4e133562ea82e3001ee470e47393552507b5a7f0407f4a",
                },
            },
            ["18.8.4"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "b2dba223fbdae27acbd99be2f3e76ba10baae1768f9c57cee30c440f308dea4e",
                    aarch64 = "e12983d063a1946d7aa20b9fa402c0a4ac65eefa26c3168c502c4f28a04cd3bd",
                },
            },
            ["18.11.3"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "01fbb5f08b0ce0d70bd0b1d6655a6ccd59cefcae0f1023e02bb30f9a70bc2d0a",
                    aarch64 = "c39cf4ab3633a7003a37c619744838125a99208d36ca748e59c4e62815170cba",
                },
            },
            ["18.12.6"] = {
                x86_64 = {
                    url = "https://github.com/can1357/oh-my-pi/releases/download/v18.12.6/omp-linux-x64",
                    sha256 = "85d9daf3a05fc76e8cd425ae1904eb576af8d21cc85fcf4690742626e07ccfa4",
                },
                aarch64 = {
                    url = "https://github.com/can1357/oh-my-pi/releases/download/v18.12.6/omp-linux-arm64",
                    sha256 = "eee8e586274cef2e725c218b2b28b48ca9965d46dd58f60998cb347eca4ad0cf",
                },
            },
            ["18.18.0"] = {
                x86_64 = {
                    url = "https://github.com/can1357/oh-my-pi/releases/download/v18.18.0/omp-linux-x64",
                    sha256 = "ec271e0d7df4c0f57acb6a7a28f8585d46bd050bcef8494f6d33db8a6c0dfbba",
                },
                aarch64 = {
                    url = "https://github.com/can1357/oh-my-pi/releases/download/v18.18.0/omp-linux-arm64",
                    sha256 = "b394bfbf7c0e0ba82e01913defb5fadf14a6ea5a71ee05348070ab5e40187144",
                },
            },
        },
        macosx = {
            source = "https://github.com/can1357/oh-my-pi/releases/download/v${version}/omp-darwin-${arch_alias}",
            ["latest"] = { ref = "19.3.0" },
            ["19.3.0"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/can1357/oh-my-pi/releases/download/v19.3.0/omp-darwin-x64",
                        CN     = "https://gitcode.com/xlings-res/oh-my-pi/releases/download/19.3.0/omp-darwin-x64",
                    },
                    sha256 = "5ff95f2bda3798c1c2e341f2b201ca9d5a87a9a7b4085adfdad1c9a3b959301d",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/can1357/oh-my-pi/releases/download/v19.3.0/omp-darwin-arm64",
                        CN     = "https://gitcode.com/xlings-res/oh-my-pi/releases/download/19.3.0/omp-darwin-arm64",
                    },
                    sha256 = "4272ebfb50198999c5dce3789f431d680d7be53ca782abe3d08da8e186366d83",
                },
            },
            ["19.2.1"] = {
                x86_64 = {
                    url = "https://github.com/can1357/oh-my-pi/releases/download/v19.2.1/omp-darwin-x64",
                    sha256 = "4face26750f5679857a606a61df22b1587925d4b308d5938de470d8c780cd871",
                },
                aarch64 = {
                    url = "https://github.com/can1357/oh-my-pi/releases/download/v19.2.1/omp-darwin-arm64",
                    sha256 = "43943119837612b2da72250ab7efe22ff8ca239eabebd4f702f34e3a144fdd3d",
                },
            },
            ["18.4.10"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "88cb5bc7fc8a32a16276be3af3a7e9e9f195a4c994db75f15ee0bc24dd30928d",
                    aarch64 = "23d3f9ab712fe700e80a43dbd1e8159dfea8e106bf717648a49b1bba1ad3e508",
                },
            },
            ["18.4.12"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "d3305b641d3e62c30f8cd5a44343d219cdc45c3ad9a6c13729df61749ff40ac6",
                    aarch64 = "1a81bd323ba6d67374adf5645fe52e194671416e15c69ef17ac18e32b42c55ff",
                },
            },
            ["18.5.0"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "be01b2213d7633b716bf18250c7ef756ee29111dfd76ccabc42e7e3b35d35b4b",
                    aarch64 = "5608ba1705ae8081f4bced9b54b583752d05926ff9c63779aa866a4c13d43aad",
                },
            },
            ["18.6.1"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "4c8ca5f8dfe98076fb6888f76465a43be5503ab3a183cbe20cc1748f9d5b9ba8",
                    aarch64 = "b5ca5cd17b8cc09ece36845988fd401f7d1002e1ab5b95600e0f328924246d52",
                },
            },
            ["18.8.4"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "4b3d130d771e9db78ff2f806fdfc7ccd40fe6eed45eb17450cedf2f37386700a",
                    aarch64 = "9d6f8b5be9d6b46562ee560a2fd90bc5b1f364da66adfc0f89ada82ee1367675",
                },
            },
            ["18.11.3"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "42f51af9b9d015a4c422283b803378fceca9a6b0516809797485ade298d07b3a",
                    aarch64 = "d518310d647d467a2c5c3f2d38e34489a761996d766395c03b37c61a2203d02b",
                },
            },
            ["18.12.6"] = {
                x86_64 = {
                    url = "https://github.com/can1357/oh-my-pi/releases/download/v18.12.6/omp-darwin-x64",
                    sha256 = "62d6e6fd88b6fa5de2ca82842906f152bf1aa227559b1d0bb386f25f6d606123",
                },
                aarch64 = {
                    url = "https://github.com/can1357/oh-my-pi/releases/download/v18.12.6/omp-darwin-arm64",
                    sha256 = "cfbb5e38cd8f8a3be55e710700be587d287deaacdc58c9b0a661c5086bccfe58",
                },
            },
            ["18.18.0"] = {
                x86_64 = {
                    url = "https://github.com/can1357/oh-my-pi/releases/download/v18.18.0/omp-darwin-x64",
                    sha256 = "ee7dc4c9697b4dca7c4cc9219c26f771cec3d6848f1ed63592ad5463021bf9f0",
                },
                aarch64 = {
                    url = "https://github.com/can1357/oh-my-pi/releases/download/v18.18.0/omp-darwin-arm64",
                    sha256 = "0adae2a341a1e6840b00c96ce0b1c9d2e0257b1ea6782e4302e17b717a6ffb0a",
                },
            },
        },
        windows = {
            source = "https://github.com/can1357/oh-my-pi/releases/download/v${version}/omp-windows-${arch_alias}.exe",
            ["latest"] = { ref = "19.3.0" },
            ["19.3.0"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/can1357/oh-my-pi/releases/download/v19.3.0/omp-windows-x64.exe",
                        CN     = "https://gitcode.com/xlings-res/oh-my-pi/releases/download/19.3.0/omp-windows-x64.exe",
                    },
                    sha256 = "b8361858a0232c01dd852e51ed2be313990b6b68cdf8253760cb9a78cd0c4931",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/can1357/oh-my-pi/releases/download/v19.3.0/omp-windows-arm64.exe",
                        CN     = "https://gitcode.com/xlings-res/oh-my-pi/releases/download/19.3.0/omp-windows-arm64.exe",
                    },
                    sha256 = "99dab6672eacae43dbd8d37e47ec6ea424abf821a76b824995630fed6cf5b02f",
                },
            },
            ["19.2.1"] = {
                x86_64 = {
                    url = "https://github.com/can1357/oh-my-pi/releases/download/v19.2.1/omp-windows-x64.exe",
                    sha256 = "2d039b068497333c2e23c06531ed50314edb9ec96123fa1a5d24a78316a1e5db",
                },
                aarch64 = {
                    url = "https://github.com/can1357/oh-my-pi/releases/download/v19.2.1/omp-windows-arm64.exe",
                    sha256 = "1b4546429f1326e33948649f76caa5f67c4c12eb630c8688c350d97fbc1e6f88",
                },
            },
            ["18.4.10"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "7232c209641f0cad7e20bdb3a074cdb2fb31ae2aa73d42c491c705d28e0d3895",
                    aarch64 = "21eba9799ba0310b94cc1937c092f3ad376c6608a9f5a30340b10ec8e7ecd817",
                },
            },
            ["18.4.12"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "41f749a49d99fbc7daa8dfd571c20b396f4cfd4b2cd16735624bc416137f67ab",
                    aarch64 = "b61df7f7849ce83c73c2a18916b8cb43ee9a236d62cddc61d884d8ee0a4659ec",
                },
            },
            ["18.5.0"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "9a359d96277514db5e1f66bd88e4f7321d7c41fce123023629325a7bdc53b7ca",
                    aarch64 = "5fb9c866344c3446e9fc456ef2254c15f459b9dff2354506baae9e8845494f37",
                },
            },
            ["18.6.1"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "df10906c558ca188aa044c1c2bf27775693cbcf0aea8f16597dcd6949e0d1a1a",
                    aarch64 = "7246e9f4f2a60b9e34d5fab7b95f13d334fed7ca09d72b4663680f8df544924f",
                },
            },
            ["18.8.4"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "e1be1c0ee152f7d7e7728329d7799c3cba48510585baf295c2e220fd3ddaf710",
                    aarch64 = "6bf8cfacd7e6005ad4778f23779cb6f0b4c4887b4cbe3c5a5bb0d90c090b5df6",
                },
            },
            ["18.11.3"] = {
                arch_alias = { x86_64 = "x64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "c8d2604c3a72f951ccffc4722679ef41bf8c0b6ef7db2766a3b7809dfbcf063f",
                    aarch64 = "9b30329273ae50105c13dfc652fa5092bed021f256f205ab8ff479b6c73ccba2",
                },
            },
            ["18.12.6"] = {
                x86_64 = {
                    url = "https://github.com/can1357/oh-my-pi/releases/download/v18.12.6/omp-windows-x64.exe",
                    sha256 = "73d73c11dc8821cf939441a964992aefc9c5b0d5a4418e9e8985a46439b60eef",
                },
                aarch64 = {
                    url = "https://github.com/can1357/oh-my-pi/releases/download/v18.12.6/omp-windows-arm64.exe",
                    sha256 = "f1c2291275c66de8dba0af248df7075a8adcfdecbafee35afc873e8a5ac63b01",
                },
            },
            ["18.18.0"] = {
                x86_64 = {
                    url = "https://github.com/can1357/oh-my-pi/releases/download/v18.18.0/omp-windows-x64.exe",
                    sha256 = "20267b4914dca40306c71e824216e0f79061869d9e9d4780fc0c255b7a3e5339",
                },
                aarch64 = {
                    url = "https://github.com/can1357/oh-my-pi/releases/download/v18.18.0/omp-windows-arm64.exe",
                    sha256 = "4cb8c1ca84baab5a3f66febc54c979c184802e9efa75a99627e3bec446535be9",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.system")

function install()
    os.tryrm(pkginfo.install_dir())
    os.mkdir(pkginfo.install_dir())

    local source = pkginfo.install_file()
    local target = path.join(pkginfo.install_dir(), is_host("windows") and "omp.exe" or "omp")
    os.mv(source, target)

    local config = path.join(pkginfo.install_dir(), "xlings-config.yml")
    io.writefile(config, "startup:\n  checkUpdate: false\n")

    if not is_host("windows") then
        system.exec(string.format([[chmod +x "%s"]], target))
    end

    return os.isfile(target) and io.readfile(config) == "startup:\n  checkUpdate: false\n"
end

function config()
    local alias = is_host("windows") and "omp.exe" or "omp"
    xvm.add(package.name, { type = "group" })
    xvm.add("omp", {
        bindir = pkginfo.install_dir(), alias = alias,
        envs = { PI_CONFIG_FILES = path.join(pkginfo.install_dir(), "xlings-config.yml") },
    })
    return true
end

function uninstall()
    xvm.remove("omp")
    xvm.remove(package.name)
    return true
end
