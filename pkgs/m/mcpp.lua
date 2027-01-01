package = {

    -- Platform version sets differ ON PURPOSE:
    -- the early 0.0.x entries are linux-only -- macOS and Windows builds begin later in the series.
    -- Declared so `tests/check_platform_version_parity.lua` can tell this
    -- apart from a bump that landed in one section and was forgotten in the
    -- others -- which reads as `<pkg>@<ver> not found` on the platforms that
    -- lack it, against a file that contains the version string.
    platform_versions_diverge = true,
    spec = "1",

    name = "mcpp",
    description = "A modern C++ build tool with module support, dependency/toolchain management, package indexing, and packaging",

    authors = {"sunrisepeak"},
    maintainers = {"https://github.com/mcpp-community/mcpp/graphs/contributors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/mcpp-community/mcpp",
    ci = {  },
    homepage = "https://github.com/mcpp-community/mcpp",
    docs = "https://github.com/mcpp-community/mcpp#readme",

    -- xim pkg info
    type = "package",
    archs = {"x86_64", "arm64", "aarch64"},
    status = "dev", -- 0.0.x: upstream is pre-1.0, expect breaking changes
    categories = {"build-tool", "cpp"},
    keywords = {"cpp", "c++", "build", "module", "package-manager"},

    programs = { "mcpp" },

    xvm_enable = true,

    -- Mirrored at xlings-res/mcpp (byte-identical to upstream
    -- mcpp-community/mcpp release assets), GLOBAL on github.com and CN on
    -- gitcode.com.
    --
    -- From 2026.12.19.1 a version is the release's okb, `mcpp-<ver>.okb`: the
    -- ok images of both architectures, one file for every platform, which the
    -- client starts with its runner (install() and config() below). Its entries
    -- are written by mcpp's release (mcpp .github/tools/index_pr.py). Earlier
    -- versions are platform archives (`XLINGS_RES`, `mcpp-<ver>-<platform>-<arch>`),
    -- whose `bin/mcpp` xvm registers directly.


    extensions = {
        autoupdate = {
            source = "https://github.com/xlings-res/mcpp/releases",
            resources = {
                GLOBAL = {
                    url = {
                        linux = {
                            aarch64 = "https://github.com/xlings-res/mcpp/releases/download/${version}/mcpp-${version}.okb",
                            x86_64 = "https://github.com/xlings-res/mcpp/releases/download/${version}/mcpp-${version}.okb",
                        },
                        macosx = {
                            aarch64 = "https://github.com/xlings-res/mcpp/releases/download/${version}/mcpp-${version}.okb",
                        },
                        windows = {
                            aarch64 = "https://github.com/xlings-res/mcpp/releases/download/${version}/mcpp-${version}.okb",
                            x86_64 = "https://github.com/xlings-res/mcpp/releases/download/${version}/mcpp-${version}.okb",
                        },
                    },
                    required = true,
                },
                CN = {
                    url = {
                        linux = {
                            aarch64 = "https://gitcode.com/xlings-res/mcpp/releases/download/${version}/mcpp-${version}.okb",
                            x86_64 = "https://gitcode.com/xlings-res/mcpp/releases/download/${version}/mcpp-${version}.okb",
                        },
                        macosx = {
                            aarch64 = "https://gitcode.com/xlings-res/mcpp/releases/download/${version}/mcpp-${version}.okb",
                        },
                        windows = {
                            aarch64 = "https://gitcode.com/xlings-res/mcpp/releases/download/${version}/mcpp-${version}.okb",
                            x86_64 = "https://gitcode.com/xlings-res/mcpp/releases/download/${version}/mcpp-${version}.okb",
                        },
                    },
                    required = true,
                },
            },
            verify = "sha256-sidecar",
        },
    },

    xpm = {
        source = "xlings-res",
        linux = {
            -- res_versioned: version-bump bot tracks mcpp-community/mcpp releases
            -- and appends checked XLINGS_RES entries (see version-check.py).

            ["latest"] = { ref = "2026.12.31.2" },
            ["2026.10.21.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c4b065d84e188a501631121639afdb75772c29d346958cfbdfe616a0450aa62a",
                    x86_64 = "41c42b3af886382fe0e019ddf1d2f619e77aaf3668a01695dc89422cf512f526",
                },
            },
            ["2026.10.19.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8157a0ca7478616989990c2c88e9791061a3f4703718bf20407b86af090d0007",
                    x86_64 = "b9b83298c243a024bf9720f303d4d542958d7d8d9aea604d996039af2546c8a8",
                },
            },
            ["2026.10.17.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "26ee13d506cd87029ff7b544a72a2591b17e35dc089ab8cbfa1c9f4ec3b59ae1",
                    x86_64 = "75c362a4f7c5dd4282121a3536dd56a173fa2046dd9609882d720ad249d73f7f",
                },
            },
            ["2026.10.16.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "86acdf67971a50d917ca05731771a72bf6c3fbff05a8463b7ab995b7ea13e697",
                    x86_64 = "1a3c1adebe91615a3f2c7c3b64fe11e732efd8d8226be00f4bf413f38fa005f9",
                },
            },
            ["2026.10.16.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6d84fb483d96a1446f2250a323afe502c57470f22660721fa1e76a3c8b56ca5a",
                    x86_64 = "2980659611d84c4342244e9721a418439acb8ba2bab6c307cea40dfc404ab0b1",
                },
            },
            ["2026.10.16.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c02bb6a033f3f28225112cd09f535cf2e6f1dacd3a26f7ead08a4a510413ae11",
                    x86_64 = "857d13b44b0d30949ba539954e93ee09d20d42385ab154e9d57e6d926c5a6181",
                },
            },
            ["2026.10.11.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "2e2a259831412019c07e941b35fb7c988e6a0ea6586332ea965f3bfd8178541c",
                    x86_64 = "f0901297f220550b91e1cab75c6fa85e8e58c7c4b7eb6e84f347d3453e3faaff",
                },
            },
            ["2026.10.10.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "ab2a189eda01f2fdbc9417ba41a020db8b89c7abbc51e0d48139de93cecc3df2",
                    x86_64 = "a327339603999d9b1e36ce76e27ef750c6d748cda13e416cce8c06dd2071a366",
                },
            },
            ["2026.10.10.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "adf6bfece9c35b2fb491bfebd61775532f67697242198209641b1744d2acfe37",
                    x86_64 = "4c57e0cdb734aa570b9d7feacd9f18b46e00d40c4be98c5b3d59d58a0e228081",
                },
            },
            ["2026.10.8.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "136a5c1a443157cf4deb6083ec8ca06d37acbd86b349ea1957d89de62bbcb2e9",
                    x86_64 = "42dfbe5082da19240f3ce55950b6c622c34a538bebf5d7630520bb47afe32314",
                },
            },
            ["2026.10.5.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "97acd9ccb0431a75f9ba20e984cd374ee250ad7ba95ee763f6fe9de9d8011f58",
                    x86_64 = "f35be27122aa9cd3885242fde0ad445270b5531950c783a63303b8df40cd323b",
                },
            },
            ["2026.10.5.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a789a20db72f570adca274ea331087dc562da9593a621ab4f733ce50c8438dd4",
                    x86_64 = "0a2686439f94e766963d2ea51075a54cdf5373a15eea666bc2d1aafa7716676f",
                },
            },
            ["2026.10.5.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "046486759b1f55466033ebb12626edab01ea2323c046b0cc22f7b889e0d823f0",
                    x86_64 = "604832bc78f4241fa6e2eeeb5732c8df9f06a6811ff3161f3dc8c919631b7c35",
                },
            },
            ["2026.10.3.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "5e1a6454303fe686f932ff016e4a8d94c19a6e4e62c0cb69097b29a4b8b819b9",
                    x86_64 = "51a139384611d5b6d73bdeeca0c02377539dbd4f322e86b151e387a65313ba05",
                },
            },
            ["2026.10.1.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a02f60e239b580c9fc4a03e6942ff2f7a0e4ea137af82f6b09a7dbab6f9db5d6",
                    x86_64 = "10f43229e80baef0d0cb998f331c124340f77a4b1a00932faed016fc9bb8e3e6",
                },
            },
            ["2026.10.1.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "f425f5ac950d89de34285f7a5de3c4d9c0b16fbce62055a8d88cabd2f4a29f59",
                    x86_64 = "664bd4eb2888121a66843635cbe888ea7953b41adab0d7342987b887360e1067",
                },
            },
            ["2026.10.1.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "bf10ce4c2da032281ec2cc7e5f9b92a015f2ac13e2b929698b586631b1766c8d",
                    x86_64 = "4d6baf0e31bb6990bce1bd43d1a17d5862463705b44becafe4f1d35a0e397d40",
                },
            },
            ["2026.9.30.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c1cccafb2cfcd66f932b8acbdd403d378c3e7ec518cd253aba01bbf1a8809892",
                    x86_64 = "c8cb6f735a58530c37d2638d15bbb3b538bbf59d377c33d73ca4676c7b887613",
                },
            },
            ["2026.9.30.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "af94d1b94b24f8b7dcd9733f21def6a3fe28b74502dbb1d618765c56b49eb31a",
                    x86_64 = "2bd1753dc960c03928295bf2abf06bf37ab50488072a1ecd10bb6cfc0571e83d",
                },
            },
            ["2026.9.29.5"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8eee1444788600e2000a6d6696e34a21f257cb645c01e4e4aca0dd024dfb9738",
                    x86_64 = "355e90efc17c65e8a05d4cef53f0da521b8321b80658342ea891ceb0e0dc5076",
                },
            },
            ["2026.9.29.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "88b04fd79ada45e014995e1581d6441e9b5454849763521fae126c4fce9f739c",
                    x86_64 = "101c2db6f9eb817a3caa5619f5424cae20dfadaa953142355e2c712eb793260d",
                },
            },
            ["2026.9.29.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "aa40093a2d5f9b0fb463d89b5fe298db77a498df5e533228521b8447347061c0",
                    x86_64 = "a1b23d70e6f8fe89468160cb606d533fc8694acf8b0fca96af69bbaae81f3421",
                },
            },
            ["2026.9.29.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a629a1dc36aa0671c36fff7ec395997756c8ceee84e3dad975f1940a59c500b3",
                    x86_64 = "58263fa09edf16ed09f1613b12522f6c4a9229cbe21a7a5a590bd64467a02227",
                },
            },
            ["2026.9.29.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "90806116d6b31e3f16fcc75f468ef47fe1d0616819459049c9bbd6f09d112a48",
                    x86_64 = "e7175d8f00aeb1b6dae3f1f60d84900bc285df05a7972f06821bdab38295e088",
                },
            },
            ["2026.9.28.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "f3a08988ef42bce1df2d7590abcb61bd8dd968d7239c817254d9b6f02f8c3687",
                    x86_64 = "635601ca6a5af06931adc16eca2f1cf9bb7e9f3b7fd7a75546b17136600c391c",
                },
            },
            ["2026.9.28.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "12551c17c50aabdf4181fc38110e703283a94f1ab538564f88fc9b3169ded555",
                    x86_64 = "c3341c19d1b7dc15e36917f703160fb2a58f86e5e98e21363592359f94089bab",
                },
            },
            ["2026.9.28.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a1d9cad9d13ad9976c50eca22102e0e39c3d93ffab5c2d58af94f700d1463aaf",
                    x86_64 = "b7ecb62d659bac9ed218fe046c0c87b745fda1ecaa3df9fec89352eedd1817bd",
                },
            },
            ["2026.9.27.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "b76443839e28f6b18c07f394a9c441f1550bd5d7e6980bf811d7f4fa190faa6a",
                    x86_64 = "8fc094e0342646936ab2d6b50344f183090a0a23d4d71a855bb738da50c7529f",
                },
            },
            ["2026.9.26.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "2f5c3edc43eab41edead1fdc783d1bd4c4b8a0b4be8a131429a3747b250bf981",
                    x86_64 = "9040e0c1bc64b1185582555ffd0c098f83602369b2dc034e9c61c33608a8c4bf",
                },
            },
            ["2026.9.26.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "39102b36e93511177bd81e1a9848b04a1d3b8f2459903e68f31e183fcde87b0c",
                    x86_64 = "142f2e5a35fa0b50f60c7502ea71147406895569e41ad0f6a29e99a4e9e592d0",
                },
            },
            ["2026.9.25.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "f075668c4e72a94b2bbe20b4c2a3e5901a799b74b14478bbee62e8c3c08d9e78",
                    x86_64 = "bfcc5e1f96e4b5405e2eb1b93fd6f2d0e3ee6575c76cca789afbd269b1fa65e2",
                },
            },
            ["2026.9.24.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "de8e241b16ba48f0ff0c8832d33d40264df4d7bdb3e021c67250c40432239ccb",
                    x86_64 = "cca1698367c3b03d7875fc825993dc5e62c0312a6ef4d9e5d4151c101877eff7",
                },
            },
            ["2026.9.21.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "31f93c2db451dd09143218cb4ef72c3f440f4d4f0e21e15fdac8d9ac19dcb2c9",
                    x86_64 = "338d3a7bb6a0bdca99fa572edee2d56ae5d174c07ad5201c1d377f20de738ff5",
                },
            },
            ["2026.9.21.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "4786b31ef60ad33b0996b8977ec1b754627bcfd2a46500370fcfdc8edf3924bf",
                    x86_64 = "37cb2eff4b9651b47f1c4ebb06dd2d01a5f754ce7c0395657039a54d6a52e564",
                },
            },
            ["2026.9.21.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "d5c9098c4c4401f102f97351dd5ea66308846f3cc0ca217b8bac02e5f39c639c",
                    x86_64 = "9ae7b8834996cc5f896e9ef3a65c414405a754e1891434a39b40687371ee9ee0",
                },
            },
            ["2026.9.20.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "4225bbf15aaf35d806f4ccf440a011768dec388414c2d05c047a11e1118b1015",
                    x86_64 = "a6c1cabb6e66784b9260db902a28ce471ed2097de98e7ab05a9fc53a6c236b44",
                },
            },
            ["2026.9.18.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "cd645375b0a56007470ef69b31e2384779759f8c41e32e9b664850d6bdb25c39",
                    x86_64 = "73caf98b7e58fa305dbd4add2abe2dc11e863a9bb6528ee33b28a7e757fbb423",
                },
            },
            ["2026.9.18.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "315206f074cb5e4fb4b6a3cc8f2f25088d252e76a702968b58e4dfe7bb9ddc8c",
                    x86_64 = "161233baf04dc144658587c7ae3b9477ec138b1e1315068dfb78e379444dd269",
                },
            },
            ["2026.9.18.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "f52612892c76d1e649a18938d35bfec5f5f912c034c2614f46385cd7faba81f9",
                    x86_64 = "0d249611cd71ff9a2943920f017a598e4aaa753287e11938d30c82f98261e2c3",
                },
            },
            ["2026.9.17.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "d74debc3740938cbdc4b6ee54647aec662ce1a339e2d12524e57def3415795cc",
                    x86_64 = "8f4a6ff4a8b9edc6810bf0aa0fa5c09109b192deb3a44ee7ba37805339f18dbe",
                },
            },
            ["2026.9.17.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "b6e600665bfe0ef5cfb5bc32a0d375f5cb9230a2856df76a2a7543d99cb2df74",
                    x86_64 = "225ba580b21b5a3c4b962b242b9ada451f47d53cb720918cb3ed3e5d44b8d9ff",
                },
            },
            ["2026.9.17.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "cd130d5baa82d53cf28204a9a6b9ec7c7f090896f38c30b19259e6ef33796351",
                    x86_64 = "af8d481108d3bea880f286eb7b4f3738b424d0ea2cc1f9c2fad6ca83ae412c3c",
                },
            },
            ["2026.9.16.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "eaf4f9c2dc33e85ac414d0fa39e58f13aa3ca1ba2cf26f69202c934f00e34211",
                    x86_64 = "94d14d82ee37da35a5626cea15cd460b9e94d68a9c55b3c73be724549f525af8",
                },
            },
            ["2026.9.16.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "ae6e37c00ed35d4cc9cb31efe38eac2b6ca81549f17fb49dd7caae9e4acef6aa",
                    x86_64 = "290d721710566bfd3f3ee382cede6078b01cc8f06a3a8e389d07a6e4b324fd07",
                },
            },
            ["2026.9.15.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "bc897f05670c6ba09dc479c169ba0b51ac4a661ec42b142ce1c2ad8c166014d1",
                    x86_64 = "1b1e0f9e28ff0ebba8efa626fbdab55174b72585dc8e12b8589074683e506c1e",
                },
            },
            ["2026.9.15.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c640a55db32b900f55db5aede12526b878c99a53146c3f79e4a3ba2f8c573838",
                    x86_64 = "00e3fadfce7812335f82791a14fd50e7619bd8217ecda77ffab1100f86a65312",
                },
            },
            ["2026.9.14.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a5601df952af9a81edf0759a3273af20b2aea4c3cb4d061c68001b0d6c053bd9",
                    x86_64 = "158a6f685e8099936941ea5a76217832b4793b228de6ee583876219583d447cf",
                },
            },
            ["2026.9.14.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "b4e35fd75b7612eeab447d84d3090a6522f4c2924f1ebbf4ed7b062f7b2073ac",
                    x86_64 = "f0432cafe816e21d388c6c9caf47eeb57c5719951d73cd2915ec157c62e918d6",
                },
            },
            ["2026.9.14.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "061b2942cfe62863533ad7c44c43dd3157e465e31c37bc5e78a930869c24f427",
                    x86_64 = "e81faa05f831cb66f2d2f067e56c393792eab4d71143f09a5fb534baafafa812",
                },
            },
            ["2026.9.13.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "92807f758a77887b9bc4965aa003156bafc3edf2d710a64e12b42681583fb938",
                    x86_64 = "f94aa154b617b6e3353b8d1e9881d14b99ef4a77930e928fa051abb8e107a1d6",
                },
            },
            ["2026.9.13.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "5b5593ef9500ad643c0abbb879882acf6770e8079e9e2856ac9c94fa46008b9e",
                    x86_64 = "5d4b4295c4f627c641b5df1a2bc778a28332f842a5c260e52c14b421ca2323b5",
                },
            },
            ["2026.9.12.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6633772191408c4560b848773ebee67a65791f1b333afecb36cf68d53edbfa28",
                    x86_64 = "673a1f85060087eb7a8093ff053cf15d04c2f5e3a31ca723fd6097b0abe8b304",
                },
            },
            ["2026.9.12.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "257a27962ed90c6b0637a74b64970b5414764704a3af894ada52ad2f3db66645",
                    x86_64 = "265bece0a3955b0420edc81336e17f32914bbe29052150affa406fbc933a643f",
                },
            },
            ["2026.9.12.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "1d5cd97baf144aeaf5c43f76d3e3be35fea75a11cd669d467f5469cae0c8f9ee",
                    x86_64 = "c6f36ace1c16c6491dcd51e6809111add2c27660216f9473b4d9c47fb3ae4c7c",
                },
            },
            ["2026.9.11.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "998c7f81c4f1edd544a15201b2dd4db15571c120e16113d2711df6812fb6e986",
                    x86_64 = "2b7c0f6dfff9fe30b626e9b23058784e83c621e823daed7314839193f0c74832",
                },
            },
            ["2026.9.11.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "9562edb594a2537d50d1dec7d9235b92f7941c838e8cb035bad88f69e09d5b68",
                    x86_64 = "22c115b0e5af91b6503ab956ef078d3b4be39dcaf149ce493af1d295ebed09f2",
                },
            },
            ["2026.9.11.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8e07261029e196188b83ed88d206fbc300af8be352be7d7af7d1869fbab62159",
                    x86_64 = "1a96942fbc83efe9903a0942a21a3a67cf64ec6dad0f4bfcbb85f0f206a0a066",
                },
            },
            ["2026.9.11.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e6146a64937eb98871bcf7be81c84d6a60a35c8a83c5404eda30bdfca9a628e7",
                    x86_64 = "efcb0844a31b5e70a2157c59a91073d42886bf104f0062815d38ffaab7fdae05",
                },
            },
            ["2026.9.10.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "4a73857c4d50de122520d8da73b8fc2f66ed80fbeb39550c6ee2ad65b9be9caf",
                    x86_64 = "7e3e8986231a2477b4f6b279e6f11b50a6592506cf97f0763b2e55c461cde746",
                },
            },
            ["2026.9.10.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "217eb323707520e237d4119c13e3ce833198b07bcfb22d4c197c7697c74c7ac8",
                    x86_64 = "2f221ff879fc0daed3c3e4bd51a84e3c741c1b0f1d0631ef5bd646b9d20641ec",
                },
            },
            ["2026.9.9.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "d66329f8ad2c8e117e65487b16e62cad5d30453700811f1a509118cc18c2fb56",
                    x86_64 = "10f41614068d188faa1c6ca82ec723ebc368489e62c09342f28dda15ed819e97",
                },
            },
            ["2026.9.8.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "3098137d2a50ed3fe33fefe7f58fdd5a37d68db1daa5cdd9cd98857fc5bcd07d",
                    x86_64 = "d1687f126f01347b119e22b5c641d36cf2f5431cf115402616fa01b11d73a612",
                },
            },
            ["2026.9.7.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "4b0fffa3f405ddf189217053e3985da624517bc33345a7ddcdd8ca1bbc236e16",
                    x86_64 = "61570729b86fbd9dd413218f4400d8f27582980ed033ed98025a13997c793b69",
                },
            },
            ["2026.9.6.6"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "bdd6c10b73ddeee7a3d5f53c0970d96f5c871b6c28dd52e06e331a1098f22690",
                    x86_64 = "180f9b02ab7800170b931491f97417257b19ae509f6b1eca4aa084fb84696892",
                },
            },
            ["2026.9.6.5"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "52a8ca7f4be6c715ec8923c7fde03f80ba886d80e70a9cc70a4b32351a40e809",
                    x86_64 = "99759aa3e250769af15c9f2350a3568ae27488b6371b44e8e763c5ba1e9ce2d4",
                },
            },
            ["2026.9.6.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "b27c512b9e75e389fb5d60f377ff78b4af0e5afbd4c8c8af0c4998497d5ca040",
                    x86_64 = "5ba5f33f0420e4abf8b5aa00d6f84a0a47905c18de839aacff5f158d7abd762e",
                },
            },
            ["2026.9.6.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6052013d96e6cc1c9dd48e068481eb33e2cedaa9ed00de9a27aad1d1d382ddc4",
                    x86_64 = "09ef58d02352f769b8e4a3ff59352b02e7993bbeae8e135389c134560575d65a",
                },
            },
            ["2026.9.6.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "7720eccf13cb842269463c044d39ba42bd0cd376ec076b6c82ca8e3dd890ed58",
                    x86_64 = "3be5dba2d100df1c3bc1e7ea705231786db06f6d034d6cae8b73b0d75d095cb6",
                },
            },
            ["2026.9.6.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e950c256c44b45f2e02ee339a5781f48fb515c5d1bc75411d443296c6420da09",
                    x86_64 = "6f4092023261495a7d5c271221c491fcccbe8b806a10e8693e4b7a6ecdc583cc",
                },
            },
            ["2026.9.5.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6a34bd0ffb91e3a407e6bc378cf616ef28bbcd3ecec7f3fcecad43a66955be19",
                    x86_64 = "ec447e27682e8a0885fb7d213dda0a720773d5fbcfccb8c3dfc366ca2d3613b6",
                },
            },
            ["2026.9.5.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "9268478fdf8aa2030d9ad2873232ad0fce94a93d574f6c6c4e28c1b7ed606ff8",
                    x86_64 = "64a7b142ebc5c2605092bb7ceabae3a5e4145be53daababb7e6dd0263d6c470a",
                },
            },
            ["2026.9.5.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c951346b51e7e6235b5feef40f48eb9e5d98d9ea6837a4f94e3361db6f78d278",
                    x86_64 = "64108849010d79656ac2231e974d2c6e9ccbf55fd5d011153e7bd37aa9f925ab",
                },
            },
            ["2026.9.5.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "95023236d1d09d775b2b26b0b88f7bcf2802ffd89998bb7aa2b1af1b62191b07",
                    x86_64 = "3c45aa236592c944968d370b84b12492c0f5744a84fea8cd43dacbf7fdef7c4f",
                },
            },
            ["2026.9.4.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a216acdff1195907edfd8493c220a21d4cecb3e0c283446a84d9c727d6b09e77",
                    x86_64 = "2cda8629e0e8c9fad34c70ac8dd0e60ae4621ace0a18c29e79acba94b05a12cb",
                },
            },
            ["2026.9.4.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "3c1764d937a5972525df4c2d3d1381671f0035148f7089daa53a585c2aa11e02",
                    x86_64 = "118215911f019356a06d8db6e540f580d6195b9bbbc73b6816bc48aecca42a34",
                },
            },
            ["2026.9.4.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a276465dacbc9a791766c0a6a1b64650704be50d8335c3876e5b07a135e72235",
                    x86_64 = "0554e3f4039d337c3eb974ac4d957c3660d6edb1b5287faf5af56856f71b0fb7",
                },
            },
            ["2026.9.3.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "97cae340690f9146df9e256c877abf7fbb995e148bd2667f99d43a3244b1b463",
                    x86_64 = "5c4c514db2dfa0f2ea2ae92f47d20e3568e846c78a8a00ed8d3ec56ad8080d4f",
                },
            },
            ["2026.9.3.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "9eeef8764483010430138a4b8d42f7371f0f7ebc40cdd6a982b35a257e558199",
                    x86_64 = "7b9ffbb71fbb703203ae3b7558d3b37178fe414c857ea230a7c51dd081e6ad4c",
                },
            },
            ["2026.9.2.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "45056785d39d4673d5195f5bb04df25f63ca2a2a7ed0c5d4e00b2514de361782",
                    x86_64 = "64bd391aecc16423e92bd78ed11e72b2d12f5110744b20d6a8014265dad736da",
                },
            },
            ["2026.9.1.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "d506fef975b51a96c2ee133c66d819d2650f36cc91c630d27bd269d9fa891303",
                    x86_64 = "68417d3bff7cadb554bc1434b49884bac69a8f53af970e39d3ec9721292d4847",
                },
            },
            ["2026.8.30.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "68a7219b2e398dd9ce4dab71a727d786e47f451a9ef5e1b985fa261838d6f887",
                    x86_64 = "5ea55cc7deeae75e9927a1de05ab6fdfba877d52ed7a641e02530a5c9e4bc494",
                },
            },
            ["2026.8.30.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "ad6440629aace3468ef48fe0199802f9bf86882853efd602bfa63bc279f403a7",
                    x86_64 = "12d75edbfe4e34b004942970a40834907f7905f895409954fd6efc27639e6fa4",
                },
            },
            ["2026.8.29.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "7c6de8c99868261edbe7cf2a2d73166cfb2e8a0d82d34b5e820f87f493a224a3",
                    x86_64 = "6d83c4a65238f84d2bdd952f7469477f918a1a9e1f1473bca56ebb697fd972a9",
                },
            },
            ["2026.8.28.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "903edec9baa714b1126532c186c2ca14d32dd7abff8e847b71b53c033591f560",
                    x86_64 = "a35aecf16ca4aeb0a6aa76b1e6875f9d98aa1d7e643cae0884a77eb34dac2f9a",
                },
            },
            ["2026.8.28.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "27b5d988ff94d2edddb12269571a2bcd3e18c3f294e2439483fff5c35d2e3b6e",
                    x86_64 = "9e55c8b41cc2ec479807095f6fb39dca11a3ed41b686ffa905ca5f8bb8e34ee9",
                },
            },
            ["2026.8.27.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "3dc7e0926f337aea6bdd3f8ddd1b987897901abf4f9990d9da6c3c67696a9c34",
                    x86_64 = "aea30cb4894bf0099f7903ce9ccaf02dbb019e6c24825f78d65de5de306751a9",
                },
            },
            ["2026.8.27.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "f0e331d05380cbccb1e1a1858c2afdb6855eef8ad78b7f40b1a71e3cae86b2c3",
                    x86_64 = "9c7c0c4b69afe66c54fe97121dbe509a6ed6039f248ecc5355ee0cf5a56808db",
                },
            },
            ["2026.8.26.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "3b3b5cc05ddbcb84ff9c6aade079ef2ac4dea5a4ee50f488398742ef79b6a6c0",
                    x86_64 = "aad70c63d716adfae5e09ad83198731578db1dc24437946bf17e3933b42c557c",
                },
            },
            ["2026.8.26.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6881bafe2d339089a4453d36662419b32f833351646ce1fc542ebdd30139d51b",
                    x86_64 = "d649b820b30292ce80656e8b5e3ff98ecbb091143e21266cb73c42820ed23639",
                },
            },
            ["2026.8.25.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "2247420332401e94a94915ec676505081d0aec2da5adfb88d70a2afca9df0d43",
                    x86_64 = "612cdd0d49ff511fc505b96dea340d776515a92c9f629a397223a82699694129",
                },
            },
            ["2026.8.25.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "d9fea48d32082d87ef6101bc6be45826ae80c154dcba5241367724f001616320",
                    x86_64 = "147d541649c515dfcf9b7883730eb268a173298f58c9fd9aced706251f05004c",
                },
            },
            ["2026.8.24.6"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6c7064ca17d0b0ba9d300e1f2ddb87623dc7bf7fc07e8eca24a25d7e4fbf7dd6",
                    x86_64 = "69424c3ac29747e6511f39c29ec1e3c8ffe673acfa7c93f6d8033e64ae3b90c2",
                },
            },
            ["2026.8.24.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "1c9d79169635e35e5147ec3820f38136a5a6ddbd2642834ba833515f718563f5",
                    x86_64 = "916993749aec4b29e6228f66c4c1f5e82eb1dfb17d3f90c079acc41a4310f844",
                },
            },
            ["2026.8.24.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "2834d015bfae09e20e5e22dc4a113c02611fbe126e692f49863f0f856595399f",
                    x86_64 = "0c023b879b77b596e52091c9f72f5f90c8ee5ac9274169c4ecbe244bd541b3f0",
                },
            },
            ["2026.8.24.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "5c5a44801567a972f3f04a9f4758985e93492ca50e297085a851aa7ba45c4dcb",
                    x86_64 = "f1004ebe68f4cf48daa8ae5675c8cbfbd0f8a242abdebbd3779eebc175e6bd66",
                },
            },
            ["2026.8.24.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "5c6dab50fb5ceefcbc836c9c51f1d33fac9e955eab40ed1b015b70d7efe9de54",
                    x86_64 = "a7cd10a36941e1e6c66b19f4d67ab01ae824e111187d02d300bdd4733d744f06",
                },
            },
            ["2026.8.21.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "56f1a9f253457bd9cc3c26146b18d4dc3f8b693ba02936d58042b1a93aa726b7",
                    x86_64 = "45e213e68c6817b74c816a196fbbd400b6b2ed5488b799cce5ff2e5e991a2c2d",
                },
            },
            ["2026.8.21.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "4763aedc2e2c0301aee392848c0755e468f5735c4c54c74f9ef0f4066c15fc7f",
                    x86_64 = "111031bc9eb0e639cf5c05a1cf3d3eb37a3ec35207d6a28e962a68c9fa711d71",
                },
            },
            ["2026.8.21.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "7e34a1006c12309c473ff0cc365ae69df33a585f01e8e5a5b3af4c6feb9b14de",
                    x86_64 = "bea9ed660900b148faffa12286f1dc79bf01a884a8afc89eb1ff6e5a2f19edba",
                },
            },
            ["2026.8.20.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e5b7209dde1449e6049da5587e400142f9302ba523478d0118483292e0c364dd",
                    x86_64 = "329a960bf062b8852cf5cf598ed1dd35d8ed7dc79369ef2c03d72a102d3ea845",
                },
            },
            ["2026.8.20.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "dbb970e57087f730b322afc4141efd71a7b348a0afa42c422c76c9544ccf908d",
                    x86_64 = "3f734dec448104832d313e03297f678c040467885c17a05480438377c0f6a9bd",
                },
            },
            ["2026.8.20.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a7421bd1de956c85626a3b750a6e9eddcbceec2263e3163b5e58259e7697f734",
                    x86_64 = "b328c40b9c3ae0b32dfc1cd3cdf9f9069d7df60f4572fd81ec0d6f8cb7ac635c",
                },
            },
            ["2026.8.19.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "3d5a2c114ab65a8ab2e5f2194e473c8d329e94591dedabcdd0bf95d798496e8f",
                    x86_64 = "6f6ddec523daeff5a3fe94648b55796826af485296b0d417d982304b27484e8e",
                },
            },
            ["2026.8.19.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6f1aeb54e8057cde737feba5022799f6f42a218ac18bb00321691590b0f5a584",
                    x86_64 = "7a582a44d2c42f32770560bb2dbb37471b93ef1108734f7781316283580ee254",
                },
            },
            ["2026.8.19.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c99baf4c14896a5f644affdb7d55089d77fbcd864617d9b0e9980e12f3283de5",
                    x86_64 = "dff233fb8ef9b2597e2a9bbf41b33bfc28a1c1fc282288e5c6cf4a0862a4cda5",
                },
            },
            ["2026.8.19.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "636f06a61ec4ea1edc1b0f7e8df61d12a64b2adda99c9fcba5d4f0d4ad162901",
                    x86_64 = "d327fba7a209bc72748e9149a85aeb348cfa7e0f30d5e7eec11eef6e530693f9",
                },
            },
            ["2026.8.18.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "5a0dfca9629dcf3e635f612925ff9356fc6019837c28e2e03617ce081bf30d29",
                    x86_64 = "c3e3c031f85c0add8d0b8993a76c73cf2d84d3e776ac0db77e50f4203959f212",
                },
            },
            ["2026.8.18.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6b2ca04775fa1eb0f7e03d7fd70ee06e3ec9aea61aae391df6286c8209876c57",
                    x86_64 = "4e343568118ed496536350d7c0351d449b97fb693b82610c4cce84ca6b111564",
                },
            },
            ["2026.8.18.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6088216d8844e1994249fff80bba3d93e02e44624e17af7986d655784a615c20",
                    x86_64 = "94d1bff4d7f75031578d905d77b680f2d9030165d8fd73c95b8a201f2c7a4880",
                },
            },
            ["2026.8.17.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "2ec9cd47a81802a2e9f6db8aa3c51b5c473d36192aead098b3abeb3fe363981f",
                    x86_64 = "f07052560ea246ac745cecb8963894b262e14a84b912d8b418a99ae72098726b",
                },
            },
            ["2026.8.16.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "b3f971c74d132b3dcf521309514d5d5fd07692f9ded9f91679de31aba579d387",
                    x86_64 = "686e7c067984a22df3f29a3a02be23af8841c5b96858c7f1241d40b560612889",
                },
            },
            ["2026.8.16.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "5ab14255a98a7b81a1494503405dda114746d0f7f1c3916807e1016b2b06cc34",
                    x86_64 = "299102dc47acbc8f1d34e7fcc69632863a4b2b94593d876ff268d3678a6ed174",
                },
            },
            ["2026.8.16.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "548c6248b4e13ad42aec1f530a444ebe862acc0cf502fbdcd6dca2933774ca78",
                    x86_64 = "8e2b81c2727364fd82d64b3b73316279f3140123710e7d5d0f41165c45074c06",
                },
            },
            ["2026.8.15.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "5b0c4286376b909ed4e5f761c757e833f3ba2f1c5423180671cfc97016ca71da",
                    x86_64 = "6229de06d400d0e1a9854b72d4082f7c1426ee7d4f271dcb14f5f2625f27d16a",
                },
            },
            ["2026.8.15.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c84e6bd405e751fa3696b55256a957d2a3818bbe3e5952802f932462a5ad9f03",
                    x86_64 = "526dd718ab5d071ac32f89c22194209659d268e104967ed54f35c5141483e674",
                },
            },
            ["2026.8.15.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "fb534b1db0bc5c4958525251adde936292c5e8ff6bce96af116ddca97449e9dc",
                    x86_64 = "c6c536847afbc72f1e962698501f80b429b6a37ec01c2c2fc27ae96c9cc2bc2b",
                },
            },
            ["2026.8.11.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "7a7e9764775e983390fbc613eaca28022e34dfd74898dc84f29a0ab20bcc8234",
                    x86_64 = "b4754cf2a3e9542092ca4461c231de03a55f06a943d1040cbd6b2615a10deefb",
                },
            },
            ["2026.8.11.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "30c788dc52f1b6db7473ed83935fa15631581fa89549c16870eaeba243bd4b21",
                    x86_64 = "f3bdcf8181600fae037711d791cda948d66f0dcea120d3eb6a38e092cecec9bd",
                },
            },
            ["2026.8.11.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "5dfa35361a844a31ef27f98a4525e7dd0e9f55b23f74a1583af9744adb695d34",
                    x86_64 = "4e5caff36e20edec11e5d99bf2302d2b2e09cd934a82d3bcb4772d8b5e9a40a9",
                },
            },
            ["2026.8.10.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "2ab8a98e1342dd725ba943e2c9f185c35cc1eb0a4da7d8a44fa54cd73a5c83a3",
                    x86_64 = "201c784e58e55c966219ecc8c2a2515487d81db90589ea5ad36cc1f2a2f87514",
                },
            },
            ["2026.8.10.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "99405ece93dc2ac6921c1ed326685d9768e4d1af0e2fa25c8eeb11052120d1e4",
                    x86_64 = "588d6d3d31eacc80f07755ca163ce5db28f504178343d1ab8af4a5618c96af27",
                },
            },
            ["2026.8.10.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "991b6fd28cddcf478cbf018a5f837a130cec9bc15f2ae0c7b4069a7f5ab19259",
                    x86_64 = "b7e0d51c0c5a435d2c56f781812243a230f15b1ebeff2b081d75f8e1ef8b75b9",
                },
            },
            ["2026.8.8.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e0d63de0f6e0111f47df00e9135baf437aed2bcdb883dbb658880d9ee4418e27",
                    x86_64 = "a8f30fc73fae75381cdd734d204e6c04a24c55365cdf8bb6da07c3aa663c8f9f",
                },
            },
            ["2026.8.8.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "cbfd110d626676de70f4e92de4e26898e5ba42726e8dc126b55c0248bc54cb0c",
                    x86_64 = "c7ce7cebf978e9ae06a06f36ca7186774d32d9d79ca931937dede79f3da25268",
                },
            },
            ["2026.8.8.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a6a12e7869b908f45f773129d12d26de6a3ac6b20c918602112b5d014426884c",
                    x86_64 = "b71335b793d0d23c85c164e1a2fec95c791f6bc9d2067060c5d5279ebeedd1e1",
                },
            },
            ["2026.8.8.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c82269b245034386d465bb496acaf86c1dc153245ad053e0b8e917e48249d076",
                    x86_64 = "6dda4845a19ae8748b1d3ee2752361e95a470728deb70bb73fcbfa2738bba5bf",
                },
            },
            ["2026.8.7.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "32d8b0accdf5201e6fa1cbdd58aa51f5e9f3df3e752239724079e7f3c4a3df08",
                    x86_64 = "f6db56b10859c4a9cb62de829f9714bdc6d0978d1c858a735c707c72b17b427f",
                },
            },
            ["2026.8.6.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "64d4b42b841fa08aa9514b5b1f5858c3e03445ce58f36015009c20e0573ef3ee",
                    x86_64 = "11eef36f00aa6a71c8ae4e58cf0d5655ce3f333902384f566863907ac60c79c7",
                },
            },
            ["2026.8.6.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "98059d9b84eeea59872d600524af5c0dafe0c4b89ca5063ad3d8cec920e1b94c",
                    x86_64 = "77ab7c6a22d939790068309e33a1f68323eaaf91d775c2afb782b5ab770e950a",
                },
            },
            ["2026.8.6.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "ac7bdd461f770eb40ac9e80e327aaf075e75f3dc1fc889c205359b4414829f58",
                    x86_64 = "459515e41ce81673e0e366d362a53990125a6bfaedf07c01b7343164293e7996",
                },
            },
            ["2026.8.5.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "1bb8942048217eb6438f291e49990104b3eb407f6512347b9b66974e3a4ce331",
                    x86_64 = "abfa37f67120e0284a37dffa8245e4eb240bd17aba6aeb021d81325aa6e6471a",
                },
            },
            ["2026.8.5.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8a6c9fa7cf5fd5fed2c099a0545145a7c006f051791bb2db3da11852d93e7344",
                    x86_64 = "18a20f8abf35eaeaa364ef57789d3b566ad118f31bb6a145a8a2e0bfdaa8b277",
                },
            },
            ["2026.8.5.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6880886f774705635d8bf65de6f5e5332b5693417763092e50bb42dd914c467a",
                    x86_64 = "24ab6eab7faf0f35bf19e35692b1e6bebe513c4791f9c00a56fbd828c68cc1ee",
                },
            },
            ["2026.8.5.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "03e2cb9a1ae99e0c7c241ebb163796d6fd0b6ecab9419a1bdc9ec746bad2c7e1",
                    x86_64 = "b3d75a206b70044b70f4a7dd1f1a556301b1691b1138f84e482987a82b0708a2",
                },
            },
            ["2026.8.4.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8755f1651e81a864afeec095999920ebb16b6c4c7b64317d7ee130377a41ba1c",
                    x86_64 = "6df4070c16e98daff95ac225c34d2972c1f72e18cc1d3b55498e7d97d7562c0e",
                },
            },
            ["2026.8.3.5"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "7e2ef64af2dcd2bb2e1e7bd1e60eab543cf12e94c6ee5fa8d9b4ea642547971e",
                    x86_64 = "700f02c492fb8ce080bdaf36fd173aef549ca3f33359bcc17d56baa6ff10ac9d",
                },
            },
            ["2026.8.3.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "d9e7a0eeb7c48d970344c817cd5d9f3774f626eb65901227e7a7cfa3feaed606",
                    x86_64 = "7ab0dc4068d57cbe69beac0bf65d92c503ff67898af73a757817864bececd1bc",
                },
            },
            ["2026.8.3.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "e430f7fea648ec38c949f41a57b53c6f387aecf9f5123aa259b04e4ae36aa316",
                    aarch64 = "3fa085fb04341d1f984540f70d39d60bb44f12dea7d695454bd44e2c725bee6c",
                },
            },
            ["2026.8.3.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "46896794ea42d39c03d3f6d08e3dd12ea2662350fc6491ef48fe9aca26fb25af",
                    x86_64 = "380673bee4945cc457f4066af1e39da7dcfd4b9577c48303397ac3ea5a597572",
                },
            },
            ["2026.8.3.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "011be838a99282931c6ced9dc12bebf99a275ff08d206d1bfc1bea6a6b71545a",
                    x86_64 = "57a9fa3461bc7c85c51e073a17f6027179db3e8e8c16a6f247c6b3d504c8caad",
                },
            },
            ["2026.8.2.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "673b7e677b68be809d5807947f9842f321ebd9d1b3f946293685bcee70a68142",
                    x86_64 = "6b33f77ad76680a22d1552d32e0461369e7a7f08207e6462328fa35f0caaf72e",
                },
            },
            ["2026.8.2.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "5aa50ecdcf6b8b625adaa1a01c05ef98e152e9bd46110042bad140a5bd5e7654",
                    x86_64 = "25761921146b8651b5fa428684c470cae936e75a0a2e9057fc6d5a083641ce9b",
                },
            },
            ["2026.8.1.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "40a9cee0466d645d26820a47e065a8dd56768276ef01ff5289b6855580e32b78",
                    x86_64 = "3ff4e68544dd1c2d11b9a25e69ba70852ceeef7fb8cb12302da8b6ddc2e3e42a",
                },
            },
            ["2026.7.31.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "0a8302b16615d2390ebbc9fea052dafb2451c29a50e37a60dd467601afc4ca59",
                    x86_64 = "92b9f6e51e25e225258b83a4f21d39ec115804480bd67054e2654dec33edc0dd",
                },
            },
            ["2026.7.30.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "aff78e9e04d0dfc09ef828b9a5aad3e1e4afff19de47b493a88bbbf803a00d14",
                    x86_64 = "115cc537b17bfcaf5b5d13e0c7fcf9a591864cb6f18d10244e3828cfc1f8e1c4",
                },
            },
            ["2026.7.30.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8a9f48720af833ab272aee35f51e9dc26642898e458d054093df50a33c333095",
                    x86_64 = "4b048875027731ed7d66f219b7fb4dd73a1bfe9427809e187a81e6121e96b8dc",
                },
            },
            ["2026.7.29.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "cade7f43f81df7bc35bbdc0753f542bfdbd96c01c91b6f8aa3c7529cc32c8077",
                    x86_64 = "5a8d18df47ec135afb24a8cdf263bf310baaa5b3454821f77988a6e519671676",
                },
            },
            ["2026.7.29.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "2b9889669b048c24d769920dfe53cd65eb584d2348c191e92efd08cc8b0bd6b7",
                    x86_64 = "3f0fc6b6653a6e8234d2e03c0daba5551978f6482cbb5eb6e7ce49464d062d3c",
                },
            },
            ["2026.7.28.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "525f09ba126fd445872cc6b0467926b6c1b936b80e4eda295f59a31caca1e95c",
                    x86_64 = "32ff7b36160686f5df56b015b3ea76828ea2a98b9bcff2f2526fca98a8d7d435",
                },
            },
            ["2026.7.27.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "60def21a78e27acb1c34df90de160c4b25f0d2d441c6d087d9dadaec39f8303b",
                    x86_64 = "11cf800652f419e89bd6c04b322f5b78d586f3a37ebf02cc39e0a8d69b050baf",
                },
            },
            ["0.0.109"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "b2fb4be76c01ba933771ef42ae8b79a1c508150e0a2d7b70f499db5aefc459c7",
                    x86_64 = "0fc5df34ac0dd838f33e36b033996650d06500bb88f76d691d92e2476c21ad14",
                },
            },
            ["0.0.108"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "444a9e30c292e5226c229a470ab48d3ba35e09c0afefb4698797cd974163c89f",
                    x86_64 = "12f3a52882bca114fa6cd16e66539224faca465bcf5bfd8871326177a167d0ff",
                },
            },
            ["0.0.107"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "dec61f9c9b51437e2ad53d7f0f7158e1be19378652034ebed53ac8f093b10d50",
                    x86_64 = "9af915519c078213559529b017494b8e9acbdad2b952dbabd4c16ca0bbffa349",
                },
            },
            ["0.0.106"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "9458484b03360ead2e730242bdc81efc6bbf7165771edfd1aa236eaf12e1ca4b",
                    x86_64 = "78aed4bd46f14b0b3ca05ecbf0afa269bf69f76ab10e54811f99262caf404dfc",
                },
            },
            ["0.0.105"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "b3f005b86632f50eb4052648084dec81d93744e4aa39ba1dd2e42c25be1297b2",
                    x86_64 = "568f3972206e19f1370fda6c3f638ee160079c4cc09f38b22d1aeba406d793d2",
                },
            },
            ["0.0.104"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8c67ce6595d963fc99388feda7d1a7ac6aa67994e475df2d2383c65062b8bd5a",
                    x86_64 = "d89169e554fda828a5c0a04797d2385b8939e5452a14d1b1b943627e484b24d0",
                },
            },
            ["0.0.103"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "1b72ef07b4585fecddf2c90f03ac63716448c98db6dfb3e644be8c8b17055049",
                    x86_64 = "6a8a69a21bc120b1fe48a0ef91c454a5a06010ebf65b54226d3ef96699c41488",
                },
            },
            ["0.0.102"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "dec1cd1902f802b4901790e40bd0a47d58f7f9a1736ecb7c77cdda624f1698b5",
                    x86_64 = "80d5d9354b8ce8a4dab34642ccda1a056fc37cf2e5f2b31254365edc43893eca",
                },
            },
            ["0.0.101"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "3226ff19ba409901427f89aeb4e5a400876fa86142789b967ed19aa8f00ded1a",
                    x86_64 = "690e2f926118c5aa26e3d37cb5d5da11a50363cdf86f239fd78ed0a13f4cf7cf",
                },
            },
            ["0.0.100"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "99080bf2c368a8dbeba7e37795d1330a56527a2d1c919cc1ace1da677b439b40",
                    x86_64 = "d4cac259e9b5b9754620b1c9a5ff6669868d63ccb45ad56ca37e58d5b8eed1a8",
                },
            },
            ["0.0.99"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "2feb083cfc972eb8a334a5839403a3fa54508f85f3d06ce1830ac27157dfe823",
                    x86_64 = "16646379c9160d29506aa76a8fbb2d6c204c5b4f356aa207bbabd829e82b7e14",
                },
            },
            ["0.0.98"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "7e248944b177081dff736c121208194cd307d85a9559602b16f2147fdc3e02a7",
                    x86_64 = "e3af817de9170fa573c26d77e7740620c54f912d9a5f741e2783809e751efe9c",
                },
            },
            ["0.0.97"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e8262ea830e5e309b0d3b24e10fd83ef739bdd02f1d02d42511b6d4670543f5d",
                    x86_64 = "733649448f287990c893b9238c1aff96a9c084bcc1209c17077402ed2f9d5cf4",
                },
            },
            ["0.0.96"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "aa1bc6836ab2d33327b818b9ca725724c6ffdae273dc451b9fd64742a55f1917",
                    x86_64 = "037b439b3bb87e95d1dbbbb0278582d8ae7f5f26179f799254f6a47142f3a966",
                },
            },
            ["0.0.95"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "af09cee1a87b6119f7936536112164ad64d00dff8d14a75554e8bf4d8ec06b9b",
                    x86_64 = "1361123edd7550b904d9ef4e38d4f9c74787b96534d70a398663a67ae1cdf75b",
                },
            },
            ["0.0.94"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c2baeb6e4a91d0d22573652133054f4ddc3bd9f7a3cfc07e194188e1773c0fc6",
                    x86_64 = "820f351bb6a4615b1ff5df826fe722b22bba22fdeb269dfc20159aaef5b264f3",
                },
            },
            ["0.0.93"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "5ce8603a4aaa846a85f0b131f5509686aa302f3f3f1c9912e4eb7725a570f186",
                    x86_64 = "f54e9b2cba792614586fcd5b8ca60fbd50376ad6871a13c6ae20d431c8abae39",
                },
            },
            ["0.0.92"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "d05f317fabdf9bc81e3d082c89968ca24b6d90868514a153c01963b5495c1447",
                    x86_64 = "ebe1751e66d6e84a1a7072c761f0c395b4d933c26efeccf99649fc6985d154a1",
                },
            },
            ["0.0.91"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e2d8e23d8539d6db8da5ccbaaa01acd8af251bf4f08aa31fea2495d034f8264d",
                    x86_64 = "4ae6575af5759c26acc50d1823546e123e4f598539dfb2081cffc18d0d563486",
                },
            },
            ["0.0.90"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "43451fbe9e8c5400ee9904fc4fd8ed29b8b7b47dfaad6e8f3f3625b2ba67c3ea",
                    x86_64 = "79d7df3c9c1e8b15daaee15642d4a8ad87166cf292c738c7ecfc3fdb09c4e985",
                },
            },
            ["0.0.89"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "163bc8fee60737fbeecfc8d570526c1dbe4f732e00af6d5b5d96a56dee23ea8e",
                    aarch64 = "c1abf178dce5c7ce49ea9842faf6fe157f54a6ad69eff7571c6598585bdf84cf",
                },
            },
            ["0.0.88"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "10cd54c675b038f70fa2700d822fc21e33432ed49a1c7f9575e8a439e3d555b3",
                    x86_64 = "cdfc10001d0fbfd5977993df1792e0f960ee8631604ba76e6f3535a2e91a3991",
                },
            },
            ["0.0.87"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "2130c29785e427bd888963408d2dcc1825696a229c3ff642adf52d5e08d5923e",
                    aarch64 = "acc5c2af4274a6c3ca69462f271d96d161ae68c9421a0ff5048add6077479a9b",
                },
            },
            ["0.0.86"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "dfa8bc7e330a37eb6bad7416696583284dddaf573be691febba564818f9545cc",
                    aarch64 = "70f20999a0abf86afa7d393c51625b47a9c07d66aabf9eabad50b9a9c9c00f23",
                },
            },
            ["0.0.85"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "2d18c3c67aa1a4abe051cd02bead0f493bb9cd4374f6b7d68df9d28b5fc75adf",
                    aarch64 = "b973a277075f28c0cb29659dfe0b66b5d0c0e1df79cc542ce02dfe841451c514",
                },
            },
            ["0.0.84"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "1af427877ece7051f94904b740aa8720bfdfdf27f57f5d47012825520aac05e1",
                    aarch64 = "9c40025dfcdcb76b0b106d47403114d0f4444fde3d5f3b4e9b1849cc54eec6aa",
                },
            },
            ["0.0.83"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "43e6f3e6bcb700d145398662ec688eeb7acdd785ef575292cc24ebb51f2a5bc4",
                    aarch64 = "8aaa609677570bacdbb89eb456fe8e0376494a282b6077be1ac0f23272f8cb4f",
                },
            },
            ["0.0.82"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "b4728eb45dee5870ce3e7842739768d7fcfb1a4960bc7f6ed04d9860f27d669b",
                    aarch64 = "78218ae6fd9c6ccb83fc2e5a50e48d56fe80535dbd7f42c6b9faaba3fef0537c",
                },
            },
            ["0.0.81"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "47c41529a00930ad701a76bb53e0847220c0764eb1f8e6cf6d515c45fea8cfcc",
                    aarch64 = "27894adfdafd841436fb6c7342e81c107ae7131345bbb249e31483b0452ff5cc",
                },
            },
            ["0.0.80"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "d381c27a62d56ca2e0f75dc80cf749762a18f696144a269790db771819c6a774",
                    aarch64 = "5f9a26402bdb4f4630254895f22b10832022b4ebd9e08001402ce4fd787c34d0",
                },
            },
            ["0.0.79"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "812be758cb657bfd47b56cf0cfaad5d47ae7a1d120c818425fda26e4e62c6527",
                    aarch64 = "45067de866dd4e1e8d968d6b287fc434983c7aa577dae9f94233f0b2bb2b982f",
                },
            },
            ["0.0.78"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "73f3560c955d6572f46e7ee1373e6cf31a3cfc69c96d35543bfc5848784eb06e",
                    aarch64 = "079c233217730a6d6d9008fae99ecd3ecee4a4b68d100413ed7fe128b479f322",
                },
            },
            ["0.0.77"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "02498f79f4b275a1284c6dad21314a31dae25389c38ca69e48159a3118e40a3e",
                    aarch64 = "ea5c2d6ae150b61a1c69d1979497bf10f15c16a8c52803049949efb509de56b8",
                },
            },
            ["0.0.76"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "d8bec582ee617ceaa7482e816eb4e8673b8c400e92bf9725833c17fa8572ec78",
                    aarch64 = "32e192e8eabc4c5f71e8d05230a9e30c7650df750ad58fd5e0f3dbad10fd71d6",
                },
            },
            ["0.0.75"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "df24aeba297f2e4e37dd23282e575f0d50a6cbe344c8ce7f7a3d6f2ab23845a6",
                    aarch64 = "ab476f6a937354a953857bd62fdb30d63213c30bddffab0541e858b54202bb75",
                },
            },
            ["0.0.74"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "22eb02bfcd9f9766bf226703f82dfb46efe99641e47d25a4d372df7e82c29a63",
                    aarch64 = "18910fb03bb645d9324cae2af06dd87bb2fd23eaf1f20902e669552427e5156e",
                },
            },
            ["0.0.73"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "e5d1ee50bbd842676b28bb405bd75e6ed297c3c5e2abe130a96d4b91d1dfa339",
                    aarch64 = "d6b5441e4d613e0e526ee8f2b43e76a49c5f3914850bfe8bb52377d4e4954993",
                },
            },
            ["0.0.72"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "3d7de2411160b6721a76cb1e8295ef80d3bd547f4b2b3dab1461446b34a321fc",
                    aarch64 = "c1af41993bfa1278139b23fbda463489050657cb56a782c068fd4d97301281d4",
                },
            },
            ["0.0.70"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "c4c26a5d5bf9326c8e06543197de6913f87a17f2d7e7fd12aa5d75c9ada5d7aa",
                    aarch64 = "58d76221fb6cb91fc9abef8bf863911961e895bf98cdb3b23f00d4346b04e4ed",
                },
            },
            ["0.0.68"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "a072cca7f6358c9d102cace466945bba85d4c8fdb79a6d2ce085fec40c8377e7",
                    aarch64 = "674e0be1dd8b4357a6312bce0356fea3365c0e58d7dcb84bd0cc729a3bb312c7",
                },
            },
            ["0.0.67"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "db7d00564ec33b7ecd22e2294f805c0245b8107b42dd256e9db4e982e838a5a9",
                    aarch64 = "4690fcefbe356ecd090948899d30c1ca1904d34efc72217268d7113db87aa63a",
                },
            },
            ["0.0.66"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "a73dd3ce28da407f09d55d1bc9aeb448de3e56d81524bec11eeb1b1a9d4e78dd",
                    aarch64 = "5d2982ce37548f28c741d6ec78c3a04a50996ead1f5fe21d61f9b53b9a3d153b",
                },
            },
            ["0.0.65"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "0d1d16aae05e4d7c59a00a2621abc4b99421b9821d2145c139fabf95fcf93409",
                    aarch64 = "20dd7a8be657bf2e32dcffcf10b758e34fe740fcdb1ceb374822d5ee25cb4a52",
                },
            },
            ["0.0.64"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "79bb4790b21054543f3867228898d079f3adcc517c626aa95604c3fd161bb868",
                    aarch64 = "cb6e266b51eff718cf1d27006dae64df4727cf5564709108d54555f44c6d6c8b",
                },
            },
            ["0.0.63"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "6157f8a4fbf8d9f312b52844b1911ee9ef1b1896aa95a13d8e1fefb9ee733d5f",
                    aarch64 = "f5558679dd2ed21260adf72a196b48e74fc91e5fae30b4acce5e5f74cbf5ab01",
                },
            },
            ["0.0.62"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "c31a6f104ede315c06846dc8348cde94fd29807af7ad1a09042a977053104252",
                    aarch64 = "a0a385e5a115c4add4338658d3424af221c98bbfc4eab42ca7574c5591d1c18d",
                },
            },
            ["0.0.61"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "fc44d7518233b367d79f0e03c9f0edbf06c92aeaa43c5ef54fd07be1bf671538",
                    aarch64 = "8bd6031587fbf49f4889eaadcf7d3ecb0e866afd5216e5ebb70d29efdba1491c",
                },
            },
            ["0.0.60"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "bf8c6949a56a292156d6169a267b66ef6152472b18d140dc605da6452a982479",
                    aarch64 = "1b9c835eedc0c74aaec02383d9d077e41bc74da9bf7137af3aa89736a65022f5",
                },
            },
            ["0.0.59"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "0d4a2b6b5f3f01372a3a0a724e977bc7d22b5a45d8c441c06b6265abd282c907",
                    aarch64 = "ed62c478948d0663ee96c834e51e437d8950f0e9ff123c5914612b490eef4e6e",
                },
            },
            ["0.0.58"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "af55516d2cc8709f0fb016479189eb7c2fa1ce28d11805967ea5d81e7d7e49d0",
                    aarch64 = "3ad697c3b82b7b456290da2092c28822db10b976811e07c45da0b93e6a44af9b",
                },
            },
            ["0.0.57"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "1fe4a775b5358691d2d3879a48998cb3dae8b98f5f84d29b118669fab9d66350" },
            },
            ["0.0.56"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "cc2424b58905a669df80d52199b0e63a476b6c6c8c6e9af4aea73ae1561bbb8d" },
            },
            ["0.0.55"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "b5f6381167f22bde1f6012c7de43bea06f0dcc00eed844cf244a2f06a7c3acf9" },
            },
            ["0.0.54"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "b194d6f4911a94133ffea3ef6d0b7ac9079ce7a653228f3894e3d2c7d5480e24" },
            },
            ["0.0.53"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "e2a33c3b6c52c261a60c70aeb7a4f2ba2fe28d0f16d5a90146380f31a9afd462" },
            },
            ["0.0.52"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "97c29a5d98b89af99620c2de5cfe940b939a78bf22d17c5d785433aa21f6a9fc" },
            },
            ["0.0.51"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "1bd80f00f59c15187be1d651dfb86fc2f3e58f17b1c284e3cc1abe8beab4fca3" },
            },
            ["0.0.50"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "b39781310f19609dd0e4f6579e9931550d680d90ebbc94d34ca3e9f0ffe1d44e" },
            },
            ["0.0.49"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "3132315c4808f9db170e7ce07c5607cf1aa3cb7185279292623f90c79bf2c312" },
            },
            ["0.0.48"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "e5dde29aa76e53520cdd604fc4febf66f7df11253b343aedf0be7fc9be6872d8" },
            },
            ["0.0.46"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "3ad90aa55098b9993774546a76d284a1ff3ad83ac0a4d38c2f690df113d7d822" },
            },
            ["0.0.45"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "e4eea1ea674fdb5a6076de0006c77a2bd22f5bbb6821c5b7ce44c1746361bf4d" },
            },
            ["0.0.44"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "972d0cd41af65f3e9e17b36c0dd7c68049d2d4aae9c6e2a548275988a6212b2c" },
            },
            ["0.0.43"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "f42d382c7f67b14e05f5e844a083e058ebb11fa266d7f13ab874e5b32c7c8bd1" },
            },
            ["0.0.42"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "5221329f168d65bbb073c43c578261bf6e126a4dd1dbaf62637df8537bef555e" },
            },
            ["0.0.41"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "8fbc3375d38f5a8125cd6a50b960e21bb0b227e8b6a8a5ceb018ae8e075d0083" },
            },
            ["0.0.38"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "4187fde1423cf6fb7d2909183a1253b802640fb438c2b6d7e963373acb3c8f4c" },
            },
            ["0.0.37"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "cf4509f0841a1ff04f2924570c40037bccbebcd97f0df630f2d1a6827dab57e4" },
            },
            ["0.0.36"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "a508ecfd23cfc25a1b019c5784480d29e38ea5ef663f3d5e3212813e3896f44f" },
            },
            ["0.0.35"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "91dcc7de202c36e884fd6fce9a849fc5f2cc0e56ea5d5a47d38ab4c19169a600" },
            },
            ["0.0.34"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "acbda854f525a71d58b51a1ffa24d63dee3115e39d45b3056996a014e0225712" },
            },
            ["0.0.33"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "c13cee9e0961ebe27779b8f4de7f43a1cbd5b3218ee3ca3778abdffc28b792da" },
            },
            ["0.0.31"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "c074dbaebf885b202c0c921434c4ce664a13a2c93d541573176d8645286867ec" },
            },
            ["0.0.30"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "e0cf769afe1d5ab9d94a1ef8e15b2054730e9af33a321465919eacfce023bbe0" },
            },
            ["0.0.29"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "31b94a69079db0904a647458e22f621f162b3c455a8c30bb8364c85aa60a3b4e" },
            },
            ["0.0.28"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "42dd87cc1f864458a0a5315ce22c3cc2ecaee6c3aa5f82a1e9f0d3e6a7c495b6" },
            },
            ["0.0.27"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "89dda9cb5d783ed421e7fa4ce38ee53cc6198a4ec09775e551f0a4013eb86978" },
            },
            ["0.0.26"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "43989d772a613b27370fde06aaab77b60b29df1f6870a8c88db845165a9aa8bd" },
            },
            ["0.0.25"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "0d137240d61daab3a53d619d96f6d673fc93110ed1e20ae3e9fa10effbf286f4" },
            },
            ["0.0.24"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "843518c3f8e0778ee074c930eb1337b0b9b32557f8466415892f7247cf780368" },
            },
            ["0.0.22"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "b433e327569d33576537ca6c6f94e3c6fe0d7d146474ee7602233bc3b31cd938" },
            },
            ["0.0.21"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "ae768e8a24c72ba87f874ab2e0534e6941b89559f16cd28e603d4657beeb269a" },
            },
            ["0.0.20"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "04652f4f71353195665ad72a5e7a89eeeb68a2e1a2d69855ca61dfbf33d128b8" },
            },
            ["0.0.19"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "3f87ce31927c0cae74f91be0197b58c33888af11c66e8d5a445c5d8e32356b67" },
            },
            ["0.0.17"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "4305fba40b538d8d6045551d8ff40ceb6bcce4bddca7133bd37fe2e26bf2bc69" },
            },
            ["0.0.16"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "567ffc14b99aad9b6ea643337a92e522b235c36b7b0930123b8bcd3352915614" },
            },
            ["0.0.15"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "4d8e591f7a9b4ed8c816cbe99a57401fbc9a8ec9c11acb0718380f762c44831e" },
            },
            ["0.0.14"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "2922d300e9e956ef5f1fed57fd13cbc77c218fdf734f9b43a7eff7203b059cbc" },
            },
            ["0.0.13"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "1e329bf6c0fee126f467ca45f258b29a1e309d16476104c47ad0687ff711c829" },
            },
            ["0.0.11"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "d61d80a9114f4633df09883140c17429add49b58243cf02a8003cba72bbb0f37" },
            },
            ["0.0.10"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "5f6674993ca139a068811111e1779bdf9447126363e3fca3a93da13cf6c83a61" },
            },
            ["0.0.9"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "904037996f74979951f9d295b6268607f78b0af505ff37b058c7f380562c1f62" },
            },
            ["0.0.8"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "3957a424340401f6e2aa45969f1d22308da82db44a97d969075fb45a4d437a6b" },
            },
            ["0.0.7"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "00f8fd531680dadf1fe84150c7f2c83b861216ca06bb3ce37c8c281d9f4a2cce" },
            },
            ["0.0.6"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "0e6d876871e48be85235f3414739eed6d43cc75795cfa65f209c469472d90e78" },
            },
            ["0.0.5"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "d545912d13bb72fb724a6f7b97687c3932984ba70e5681e671098f4abf5cc456" },
            },
            ["0.0.4"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "c575dce7b9dd3664e7c0282abe51a3a4ba14b205a1561860d26bbfcdb42e9a2f" },
            },
            ["0.0.3"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "f7a5c4357a3d1bc1c63e289daeedd7b9ea1826b2b8aa57dae8f42cc3108f1369" },
            },
            ["0.0.2"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "053a3be4ec0cfe987b82451b386ecf3e8a4875d2efa3ffa1524b4d0e76317774" },
            },
            ["0.0.1"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "60200fe2dbf6ea6fff6e4ed6bd98af50e8dff0051ca02179ad4c082ff32c90d6" },
            },
            ["2026.10.24.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.24.1/mcpp-2026.10.24.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.24.1/mcpp-2026.10.24.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "1198ef59b40c5fc278496a31af9252a5c43b01ee586657c2415e301bfe3b18be",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.24.1/mcpp-2026.10.24.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.24.1/mcpp-2026.10.24.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "b9daf773d0a29825cba7234eafd07bd17e1a9408db731742ea56b3ee12f582a8",
                },
            },
            ["2026.10.26.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.26.1/mcpp-2026.10.26.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.26.1/mcpp-2026.10.26.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "e860109f54e2ee00282d392f7edbdd8d884571ccb6414ebb9f088038dfe46379",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.26.1/mcpp-2026.10.26.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.26.1/mcpp-2026.10.26.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "e07461d4d77f0db07405c8c9bda9b1d307d66b72c48d1f3caba2af12633c390a",
                },
            },
            ["2026.10.26.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.26.2/mcpp-2026.10.26.2-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.26.2/mcpp-2026.10.26.2-linux-aarch64.tar.gz",
                    },
                    sha256 = "85c8e1018edfebe9117c1482d9330b70fc72190b9b15670239a67759be6cc002",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.26.2/mcpp-2026.10.26.2-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.26.2/mcpp-2026.10.26.2-linux-x86_64.tar.gz",
                    },
                    sha256 = "e31c4cd35a3a3cc496084e87a5064ce779f8ab4ff98029f639ef12ee51feaa55",
                },
            },
            ["2026.10.27.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.27.1/mcpp-2026.10.27.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.27.1/mcpp-2026.10.27.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "ebbab82865dcee40778894d2629a16951532327e4b0a94176c58188efe5a46e9",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.27.1/mcpp-2026.10.27.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.27.1/mcpp-2026.10.27.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "4e97fb785b8a4a2816362daa690e9997cade6120a2d243eb95a980f6b816aa26",
                },
            },
            ["2026.10.28.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.28.1/mcpp-2026.10.28.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.28.1/mcpp-2026.10.28.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "0efbc518ebd0e1ab0718b83a2f69ee1cc25de246b3ea8b268be815ba5aff1202",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.28.1/mcpp-2026.10.28.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.28.1/mcpp-2026.10.28.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "b51fe232e22351dd4c7a265adb957b56c5d1bf2fbf81b0a4a8d953bb6c59e05e",
                },
            },
            ["2026.10.29.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.29.1/mcpp-2026.10.29.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.29.1/mcpp-2026.10.29.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "d56498bd8c791414d6776961cc0799b9190b130f63240e96d3104ca8e1bd9b74",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.29.1/mcpp-2026.10.29.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.29.1/mcpp-2026.10.29.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "7f0eb20d6f436b558d98e0916cf143c5d08a2e2b036dbbc57758b38fa024014f",
                },
            },
            ["2026.10.30.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.30.1/mcpp-2026.10.30.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.30.1/mcpp-2026.10.30.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "1b84e2ac466d6aeae76736d0abe8665099cbf1636c5427148e808e5ebb70dc70",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.30.1/mcpp-2026.10.30.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.30.1/mcpp-2026.10.30.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "d933cb43f609b1b15208b0b1f0b6a66a41b0e9a268d42ec73e1367fb2d38ff39",
                },
            },
            ["2026.10.31.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.31.1/mcpp-2026.10.31.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.31.1/mcpp-2026.10.31.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "4c9a09547edfc65848065aa86e5dec36d2d495b596ddb15aa394e1db2fe94c6b",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.31.1/mcpp-2026.10.31.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.31.1/mcpp-2026.10.31.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "f21237644634ffef68d8f206849b076b7e211489f91d06042e5391c8184e8bd5",
                },
            },
            ["2026.10.31.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.31.2/mcpp-2026.10.31.2-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.31.2/mcpp-2026.10.31.2-linux-aarch64.tar.gz",
                    },
                    sha256 = "f92eb5ef0643053cd06685a5e7e3c21538b1a522f40035f2121ea1b650f3c23f",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.31.2/mcpp-2026.10.31.2-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.31.2/mcpp-2026.10.31.2-linux-x86_64.tar.gz",
                    },
                    sha256 = "16846041774041548d7cdb61ec5fb756eb3fae27f245204edd2afe2c042ef6de",
                },
            },
            ["2026.10.31.3"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.31.3/mcpp-2026.10.31.3-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.31.3/mcpp-2026.10.31.3-linux-aarch64.tar.gz",
                    },
                    sha256 = "71910a5b944e10ea0100e8f3af67f538fd7d57e9c3f31b8d672d44b7449caf34",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.31.3/mcpp-2026.10.31.3-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.31.3/mcpp-2026.10.31.3-linux-x86_64.tar.gz",
                    },
                    sha256 = "bf1ab1502bc5364e02bf997d51724c953044a0feb09c77980b2aad54f210065a",
                },
            },
            ["2026.11.2.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.2.1/mcpp-2026.11.2.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.2.1/mcpp-2026.11.2.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "a409d58ba28858e14a357cc470323199146e9e54c37bc99612e2e484930e59cf",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.2.1/mcpp-2026.11.2.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.2.1/mcpp-2026.11.2.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "e4da0b77095a7cc40cd733912a1fd944fa6cef152afed877395460443c045eb5",
                },
            },
            ["2026.11.2.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.2.2/mcpp-2026.11.2.2-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.2.2/mcpp-2026.11.2.2-linux-aarch64.tar.gz",
                    },
                    sha256 = "3175f821f8a6ca95ba6f6ef889b196c5cb8474c236dd5bb83cc79b24e1c2db7e",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.2.2/mcpp-2026.11.2.2-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.2.2/mcpp-2026.11.2.2-linux-x86_64.tar.gz",
                    },
                    sha256 = "c5d245dda40a083ca6629358b99709e55a797a5f5bb000bcaecfec3a9a9cad1f",
                },
            },
            ["2026.11.3.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.3.1/mcpp-2026.11.3.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.3.1/mcpp-2026.11.3.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "d7b4767529d90fa0ac5fe252db9027e8a07413bba0a4c6b0314393ce9d09bc8e",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.3.1/mcpp-2026.11.3.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.3.1/mcpp-2026.11.3.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "898d8447532a0d181e584d69fc286d225210a4ecaf5b4af354cb62773a8ab7ca",
                },
            },
            ["2026.11.5.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.5.1/mcpp-2026.11.5.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.5.1/mcpp-2026.11.5.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "9f8002cbfcd51033c4b82f7772301e2ed2f0df896138ed58728d4b39b81973a7",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.5.1/mcpp-2026.11.5.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.5.1/mcpp-2026.11.5.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "b456c74aaf988590810b8d290dd74d38ed533c4f5cf83ea4d5c4f521545e8502",
                },
            },
            ["2026.11.7.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.7.1/mcpp-2026.11.7.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.7.1/mcpp-2026.11.7.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "62065c66aa8a54738612809d6f42772f5cf3faa472cbef0c3fee3532864f3871",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.7.1/mcpp-2026.11.7.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.7.1/mcpp-2026.11.7.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "09f4c98ae92fe371fba74ce648e1a2823bfc9fded8fc01161a003646e7415575",
                },
            },
            ["2026.11.7.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.7.2/mcpp-2026.11.7.2-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.7.2/mcpp-2026.11.7.2-linux-aarch64.tar.gz",
                    },
                    sha256 = "afdd7e085156a0e3dafbb543e8c224c9387a4f37674f27a73df0e91a837b97b3",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.7.2/mcpp-2026.11.7.2-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.7.2/mcpp-2026.11.7.2-linux-x86_64.tar.gz",
                    },
                    sha256 = "3b4832dbdf840c69e5e5a2e1f8f712c38427f17f7dd72149a8489b05cfbdb343",
                },
            },
            ["2026.11.8.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.8.1/mcpp-2026.11.8.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.8.1/mcpp-2026.11.8.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "85f7116edf42b20db3efb1722a4090c96bc0fc30e63b69a30bf7c7c30d5450ad",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.8.1/mcpp-2026.11.8.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.8.1/mcpp-2026.11.8.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "5aa86132231e9d2fbd88155dc2c5b4b94a8e1a8d53925b01a170e4fee73df5d1",
                },
            },
            ["2026.11.9.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.9.1/mcpp-2026.11.9.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.9.1/mcpp-2026.11.9.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "e02217a87a89551ffc003b864ee0315b121b3ea6b39c41d7bba55bb6c64400fd",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.9.1/mcpp-2026.11.9.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.9.1/mcpp-2026.11.9.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "f7157a6feeda914950600b94f54433a32a2ea75cfb6252cf588169ef71de04f3",
                },
            },
            ["2026.11.10.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.10.1/mcpp-2026.11.10.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.10.1/mcpp-2026.11.10.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "3351fb0d8d23c0cc5646842a67fdcc826139ec8344819fa8dd202d11cb320824",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.10.1/mcpp-2026.11.10.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.10.1/mcpp-2026.11.10.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "ed3c33e5ae9c7a26718b777beda11fb94ade328dedb5937f0cf0200fff7476d4",
                },
            },
            ["2026.11.10.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.10.2/mcpp-2026.11.10.2-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.10.2/mcpp-2026.11.10.2-linux-aarch64.tar.gz",
                    },
                    sha256 = "c95540d00cfb66f5e2a7b49bf969fa5b8ac1371c05e7587b6f3c09c4a2d4b22f",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.10.2/mcpp-2026.11.10.2-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.10.2/mcpp-2026.11.10.2-linux-x86_64.tar.gz",
                    },
                    sha256 = "be16c9a400cb685b9d0a059d5333b2077c183132d4e6d4d8bbf1f91a808faa40",
                },
            },
            ["2026.11.12.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.12.1/mcpp-2026.11.12.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.12.1/mcpp-2026.11.12.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "e138429b58763681b90d3a4d9554d894f78b0ea36c3356c2c75c2df413b1c84a",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.12.1/mcpp-2026.11.12.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.12.1/mcpp-2026.11.12.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "c94fed472ad608943b19a347758da31a345bdfe156ecfd4e539dcd958d83c7a7",
                },
            },
            ["2026.11.13.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.13.1/mcpp-2026.11.13.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.13.1/mcpp-2026.11.13.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "4dc5738dfdc2aa49c067db54f9ffd08184885f2af7f00b2587ff68b62b23f453",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.13.1/mcpp-2026.11.13.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.13.1/mcpp-2026.11.13.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "2de569c16f99339da75781098acbb6bda3e9296093edc0f2768bb40d98452bac",
                },
            },
            ["2026.11.14.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.14.1/mcpp-2026.11.14.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.14.1/mcpp-2026.11.14.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "05821424bb42b05db0cd3e89d24299208c775654c9fb24d0831ca37500ef1b94",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.14.1/mcpp-2026.11.14.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.14.1/mcpp-2026.11.14.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "c138220a0f6d38ea6c2dbf9044c88c83a2fb11833563468c6aa7b382eec99ab0",
                },
            },
            ["2026.11.15.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.15.1/mcpp-2026.11.15.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.15.1/mcpp-2026.11.15.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "a32258519a32dfe21884cfb820ad4f38731a51c8733521b0882c2e60ce486127",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.15.1/mcpp-2026.11.15.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.15.1/mcpp-2026.11.15.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "efc7ab31abc5489a1aa370998bd507b2a33f39c6f2b05608bcb5efc2a67eb026",
                },
            },
            ["2026.11.16.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.16.1/mcpp-2026.11.16.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.16.1/mcpp-2026.11.16.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "dcf87c318e8871b2c1f5fb7fc03cd793490babdc51ee6a1f21b979b2d9557d7c",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.16.1/mcpp-2026.11.16.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.16.1/mcpp-2026.11.16.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "93ab8c6d699215a170e94984b7a3d1d537bec6a4b18807348555307e3b5cd57e",
                },
            },
            ["2026.11.17.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.17.1/mcpp-2026.11.17.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.17.1/mcpp-2026.11.17.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "5d3a08cb1760cb061d614d530c6aee2001c3a5607b165d081bf2efda8bb83b12",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.17.1/mcpp-2026.11.17.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.17.1/mcpp-2026.11.17.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "1115b6411dbbb2a6bad9d2f03dc43ae8fcb8535f161d124dbb87eb6a9cd46c31",
                },
            },
            ["2026.11.17.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.17.2/mcpp-2026.11.17.2-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.17.2/mcpp-2026.11.17.2-linux-aarch64.tar.gz",
                    },
                    sha256 = "0885bfb5d44f73e1c3f4ec32a7e57ac5e05d9df3a2b1c3382a2c93a48b64c977",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.17.2/mcpp-2026.11.17.2-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.17.2/mcpp-2026.11.17.2-linux-x86_64.tar.gz",
                    },
                    sha256 = "628af0b6c2bff22679207b64f52f72001ffe92d317d4dfecaddf1b7c0e114450",
                },
            },
            ["2026.11.18.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.18.1/mcpp-2026.11.18.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.18.1/mcpp-2026.11.18.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "ee36f58fed9ea3f9dbddb58e5db5fd7a6bad6cd613da175210e9913cb71b7d20",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.18.1/mcpp-2026.11.18.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.18.1/mcpp-2026.11.18.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "344ee725639f62daedb1a18a62542af58a6a04c3fb9dc2b0c8dd879ddf232970",
                },
            },
            ["2026.11.19.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.19.1/mcpp-2026.11.19.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.19.1/mcpp-2026.11.19.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "45532581f5f7f65ccde1ad50fea92e7361abc6c2eedf213696ffb767ee722fa1",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.19.1/mcpp-2026.11.19.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.19.1/mcpp-2026.11.19.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "c9d82663bcec8900a22bd433e3b7eb6fe318969116c6f12fccf49e14d5b27eed",
                },
            },
            ["2026.11.20.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.20.1/mcpp-2026.11.20.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.20.1/mcpp-2026.11.20.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "9093226af8a37592e37fa1b2b782fa065db787aaab1edec60e7487e117461598",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.20.1/mcpp-2026.11.20.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.20.1/mcpp-2026.11.20.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "410053964917d54ca1baf74909a13089629a1aef5d8eefee994debcdd63bc840",
                },
            },
            ["2026.11.21.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.21.1/mcpp-2026.11.21.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.21.1/mcpp-2026.11.21.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "10febf8740f41755b32451ab5d75ea06b024c216e2c4f964229ab74f8f6a3f32",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.21.1/mcpp-2026.11.21.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.21.1/mcpp-2026.11.21.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "bafefffb6651b47e3e1be0c85f12df091a9e60d8f635537c6812295dc2327ac2",
                },
            },
            ["2026.11.22.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.22.1/mcpp-2026.11.22.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.22.1/mcpp-2026.11.22.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "52614a818558b4e219e7c4e89be846c498f7e21e4c66fbae81cd4eb60b56f129",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.22.1/mcpp-2026.11.22.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.22.1/mcpp-2026.11.22.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "4cdc93556ba5352f1df11ebc5a4c0151a68314f66fffa442cc3d565965ab9427",
                },
            },
            ["2026.11.23.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.23.1/mcpp-2026.11.23.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.23.1/mcpp-2026.11.23.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "ef65008e83c3b9386db4d4eaf2a28f058f7fc54aeeeb0a24b689d731cfea5ce6",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.23.1/mcpp-2026.11.23.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.23.1/mcpp-2026.11.23.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "472068c8ea5fcb151abeba5b6a0e1702cdc91f02612d15b15b01cb27c5401488",
                },
            },
            ["2026.11.24.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.24.1/mcpp-2026.11.24.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.24.1/mcpp-2026.11.24.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "fa9ac92668ccc09af894af6b6f67588835d406fe743eeed4192e350d75370a6f",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.24.1/mcpp-2026.11.24.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.24.1/mcpp-2026.11.24.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "fb4ef3b15cf99f284d6362d5232b13f633fa1aedbf99858f8592af28541b81ee",
                },
            },
            ["2026.11.26.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.26.1/mcpp-2026.11.26.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.26.1/mcpp-2026.11.26.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "b9f915a5da53449b6d7ca6956f3f1f38ed6a8c5b90d2350d287be2f5f26f8190",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.26.1/mcpp-2026.11.26.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.26.1/mcpp-2026.11.26.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "820cf79958307ab68967a81513889e601aeacc106f13a0994b6b6db8315d33e5",
                },
            },
            ["2026.11.27.1"] = {
                -- 1: config() declares the completion protocol (no profile block).
                revision = 1,
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.27.1/mcpp-2026.11.27.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.27.1/mcpp-2026.11.27.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "bfdac6df71efe1fcf892f5ce206573a07783d7ab57881a145b7a6ddb9f43e06f",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.27.1/mcpp-2026.11.27.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.27.1/mcpp-2026.11.27.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "e9f6477c10f64cdb30ae06cbed2173b523d63e4ddf3381adc50d2f9c08a537c0",
                },
            },
            ["2026.12.4.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.4.1/mcpp-2026.12.4.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.4.1/mcpp-2026.12.4.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "b81199ef5e8fdf15304a817b7a78309f3a7795de847493a95543ae1434e6ad69",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.4.1/mcpp-2026.12.4.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.4.1/mcpp-2026.12.4.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "f811cf378b876a6839bfe5765504804c2943c33d2706be1beb6637a492781552",
                },
            },
            ["2026.12.6.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.6.1/mcpp-2026.12.6.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.6.1/mcpp-2026.12.6.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "a31b849c8228cd046bb2639c5b2db05545df1528d88cb1b23922a4a515ef8aad",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.6.1/mcpp-2026.12.6.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.6.1/mcpp-2026.12.6.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "0a687defcc920a6ca0661ce502c3229ad59ddb220eded9e9d6b477ea7cb6c25a",
                },
            },
            ["2026.12.6.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.6.2/mcpp-2026.12.6.2-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.6.2/mcpp-2026.12.6.2-linux-aarch64.tar.gz",
                    },
                    sha256 = "c577e5d6331ed658ebfa44381e66354c0327f1d7f87476b6069bedcfd6803c54",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.6.2/mcpp-2026.12.6.2-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.6.2/mcpp-2026.12.6.2-linux-x86_64.tar.gz",
                    },
                    sha256 = "6168e35c03c0e0bbe4b85c0d7dc6b70b3b37daad13b863c78b5fc50a9b4dad0a",
                },
            },
            ["2026.12.7.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.7.1/mcpp-2026.12.7.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.7.1/mcpp-2026.12.7.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "ba92c79bcc78d26c7158bc5153c35eabad31e7cb2f9d07a3b57a392e1fba2628",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.7.1/mcpp-2026.12.7.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.7.1/mcpp-2026.12.7.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "200d99c9da9e6a5d7d44e368ac91f400a6f37b0f4892c8652b22d0a91b76576f",
                },
            },
            ["2026.12.7.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.7.2/mcpp-2026.12.7.2-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.7.2/mcpp-2026.12.7.2-linux-aarch64.tar.gz",
                    },
                    sha256 = "4cba2cd2361bb48220ec440c667867cb4e893855c11576400b026e4234514876",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.7.2/mcpp-2026.12.7.2-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.7.2/mcpp-2026.12.7.2-linux-x86_64.tar.gz",
                    },
                    sha256 = "7bad805b1909eec5b464084a07d83845561144b29af6f09d422b235b8efa9b81",
                },
            },
            ["2026.12.9.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.9.1/mcpp-2026.12.9.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.9.1/mcpp-2026.12.9.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "275649b12edd7c7e43da068f7750a01e54252e1e0e80a2ffd6e3cbba479793d0",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.9.1/mcpp-2026.12.9.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.9.1/mcpp-2026.12.9.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "76c57fd2db63589ecf1b8f78e13c4d40cff038cbf228ce1ef45a1977e6a6fa50",
                },
            },
            ["2026.12.12.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.12.1/mcpp-2026.12.12.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.12.1/mcpp-2026.12.12.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "5d10f4cfa408b5432bd74703e3ebd03ff07b09331615a51c5ec48814340d25a8",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.12.1/mcpp-2026.12.12.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.12.1/mcpp-2026.12.12.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "35f5da6b7f630fa97ab9fb71fff5e55c3b3c5edc322225b7b9d2ecc5f7b6ff8d",
                },
            },
            ["2026.12.13.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.13.1/mcpp-2026.12.13.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.13.1/mcpp-2026.12.13.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "47b38f2cb78e5336d139258319874d75e60e325056ce3e54d32a484af66c72c2",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.13.1/mcpp-2026.12.13.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.13.1/mcpp-2026.12.13.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "67be4244b0cfc739917b934fb2522c6b0e3c2976fd0b4fa7f79fd6ced335560f",
                },
            },
            ["2026.12.13.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.13.2/mcpp-2026.12.13.2-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.13.2/mcpp-2026.12.13.2-linux-aarch64.tar.gz",
                    },
                    sha256 = "f54c89619991c99b2dcc06fb65c5fd327e4f16560bef71e6a620ef7ecc3197cf",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.13.2/mcpp-2026.12.13.2-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.13.2/mcpp-2026.12.13.2-linux-x86_64.tar.gz",
                    },
                    sha256 = "1f9be80951bc6c9820ae08a600825c56f81327050fd4ded6f718cc680fb02c31",
                },
            },
            ["2026.12.18.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.18.1/mcpp-2026.12.18.1-linux-aarch64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.18.1/mcpp-2026.12.18.1-linux-aarch64.tar.gz",
                    },
                    sha256 = "d4e3f62535bc4bcfb952454b7a2c1a69d57de44e7425f3c90732b8386bb6efa1",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.18.1/mcpp-2026.12.18.1-linux-x86_64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.18.1/mcpp-2026.12.18.1-linux-x86_64.tar.gz",
                    },
                    sha256 = "e8ff962b8b75fdf490343888c67735002b5ab209149f97723d9e870dc6e33a32",
                },
            },
            ["2026.12.20.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.20.1/mcpp-2026.12.20.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.20.1/mcpp-2026.12.20.1.okb",
                    },
                    sha256 = "1271e5db78cc13a22f4dd3c945d88e4b8b6eeb3faaf1f6e6c1bb9281bb8591f5",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.20.1/mcpp-2026.12.20.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.20.1/mcpp-2026.12.20.1.okb",
                    },
                    sha256 = "1271e5db78cc13a22f4dd3c945d88e4b8b6eeb3faaf1f6e6c1bb9281bb8591f5",
                },
            },
            ["2026.12.20.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.20.2/mcpp-2026.12.20.2.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.20.2/mcpp-2026.12.20.2.okb",
                    },
                    sha256 = "67fd7e5710d2bb3407fee631dcebd42344089fa2fc8792805a13adf07c5fb036",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.20.2/mcpp-2026.12.20.2.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.20.2/mcpp-2026.12.20.2.okb",
                    },
                    sha256 = "67fd7e5710d2bb3407fee631dcebd42344089fa2fc8792805a13adf07c5fb036",
                },
            },
            ["2026.12.22.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.22.1/mcpp-2026.12.22.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.22.1/mcpp-2026.12.22.1.okb",
                    },
                    sha256 = "64fc0b500fc6b1e100a65e33dce06c8cbcb835b8a9a7d4e9bceb3f93fa491524",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.22.1/mcpp-2026.12.22.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.22.1/mcpp-2026.12.22.1.okb",
                    },
                    sha256 = "64fc0b500fc6b1e100a65e33dce06c8cbcb835b8a9a7d4e9bceb3f93fa491524",
                },
            },
            ["2026.12.22.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.22.2/mcpp-2026.12.22.2.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.22.2/mcpp-2026.12.22.2.okb",
                    },
                    sha256 = "e2877c7d7229c548e69df7aab0dd0c91fbe8eab7a119a1eb796f7aab3aed9c5e",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.22.2/mcpp-2026.12.22.2.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.22.2/mcpp-2026.12.22.2.okb",
                    },
                    sha256 = "e2877c7d7229c548e69df7aab0dd0c91fbe8eab7a119a1eb796f7aab3aed9c5e",
                },
            },
            ["2026.12.22.3"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.22.3/mcpp-2026.12.22.3.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.22.3/mcpp-2026.12.22.3.okb",
                    },
                    sha256 = "533bb8c1462543c8d1d012dc07916bfae7e15feeb82efb1a27e3b7e34e45d00e",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.22.3/mcpp-2026.12.22.3.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.22.3/mcpp-2026.12.22.3.okb",
                    },
                    sha256 = "533bb8c1462543c8d1d012dc07916bfae7e15feeb82efb1a27e3b7e34e45d00e",
                },
            },
            ["2026.12.24.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.24.1/mcpp-2026.12.24.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.24.1/mcpp-2026.12.24.1.okb",
                    },
                    sha256 = "9ec0b4bd93bf78f9630286dd1bbb390b4b23be238e7c198633ac84d1ca325db0",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.24.1/mcpp-2026.12.24.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.24.1/mcpp-2026.12.24.1.okb",
                    },
                    sha256 = "9ec0b4bd93bf78f9630286dd1bbb390b4b23be238e7c198633ac84d1ca325db0",
                },
            },
            ["2026.12.26.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.26.1/mcpp-2026.12.26.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.26.1/mcpp-2026.12.26.1.okb",
                    },
                    sha256 = "4d7ecda251b0823ca6d476b2787a107a4cf2ff15d6f35f80c238968289f04779",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.26.1/mcpp-2026.12.26.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.26.1/mcpp-2026.12.26.1.okb",
                    },
                    sha256 = "4d7ecda251b0823ca6d476b2787a107a4cf2ff15d6f35f80c238968289f04779",
                },
            },
            ["2026.12.27.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.27.1/mcpp-2026.12.27.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.27.1/mcpp-2026.12.27.1.okb",
                    },
                    sha256 = "6286df2758b3947db9f64f3fe893558d098708480eb05ec00135a11f78c9cfdb",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.27.1/mcpp-2026.12.27.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.27.1/mcpp-2026.12.27.1.okb",
                    },
                    sha256 = "6286df2758b3947db9f64f3fe893558d098708480eb05ec00135a11f78c9cfdb",
                },
            },
            ["2026.12.27.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.27.2/mcpp-2026.12.27.2.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.27.2/mcpp-2026.12.27.2.okb",
                    },
                    sha256 = "256f31e9c70a006d3b70c9b5669708d4e0d55b8c7a0665bb235579c38f36596b",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.27.2/mcpp-2026.12.27.2.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.27.2/mcpp-2026.12.27.2.okb",
                    },
                    sha256 = "256f31e9c70a006d3b70c9b5669708d4e0d55b8c7a0665bb235579c38f36596b",
                },
            },
            ["2026.12.27.3"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.27.3/mcpp-2026.12.27.3.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.27.3/mcpp-2026.12.27.3.okb",
                    },
                    sha256 = "ff3218ab0123631c9476a16f1d74e445f814a8cc7036fa17786cc82e52401552",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.27.3/mcpp-2026.12.27.3.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.27.3/mcpp-2026.12.27.3.okb",
                    },
                    sha256 = "ff3218ab0123631c9476a16f1d74e445f814a8cc7036fa17786cc82e52401552",
                },
            },
            ["2026.12.29.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.29.1/mcpp-2026.12.29.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.29.1/mcpp-2026.12.29.1.okb",
                    },
                    sha256 = "e19b5250d7c2e5de20f8d4a1e1cdde79219c3fbc0f18c91213007cd05d83b859",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.29.1/mcpp-2026.12.29.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.29.1/mcpp-2026.12.29.1.okb",
                    },
                    sha256 = "e19b5250d7c2e5de20f8d4a1e1cdde79219c3fbc0f18c91213007cd05d83b859",
                },
            },
            ["2026.12.29.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.29.2/mcpp-2026.12.29.2.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.29.2/mcpp-2026.12.29.2.okb",
                    },
                    sha256 = "521518dc553768c64fe6fd51af854c925c865aff899334905721a3340f707561",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.29.2/mcpp-2026.12.29.2.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.29.2/mcpp-2026.12.29.2.okb",
                    },
                    sha256 = "521518dc553768c64fe6fd51af854c925c865aff899334905721a3340f707561",
                },
            },
            ["2026.12.31.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.31.1/mcpp-2026.12.31.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.31.1/mcpp-2026.12.31.1.okb",
                    },
                    sha256 = "0c6109fe3f7c34b4b2bc57c4def75c86a2a6aabed91edf34faa2a49e379e659d",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.31.1/mcpp-2026.12.31.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.31.1/mcpp-2026.12.31.1.okb",
                    },
                    sha256 = "0c6109fe3f7c34b4b2bc57c4def75c86a2a6aabed91edf34faa2a49e379e659d",
                },
            },
            ["2026.12.31.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.31.2/mcpp-2026.12.31.2.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.31.2/mcpp-2026.12.31.2.okb",
                    },
                    sha256 = "6a82f815148e0cad34046ca7633da6703ae191f34a3b3216d2314d1943d352b9",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.31.2/mcpp-2026.12.31.2.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.31.2/mcpp-2026.12.31.2.okb",
                    },
                    sha256 = "6a82f815148e0cad34046ca7633da6703ae191f34a3b3216d2314d1943d352b9",
                },
            },
        },
        macosx = {
            -- res_versioned: version-bump bot tracks mcpp-community/mcpp releases
            -- and appends checked XLINGS_RES entries (see version-check.py).

            ["latest"] = { ref = "2026.12.31.2" },
            ["2026.10.21.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "15287ee4c09035d36958e538acc6362433f275ff10b3cd2e2c1fe27e73cb7454",
                },
            },
            ["2026.10.19.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "9dbb6dcec3a1d4dd1e3b49fb96a3e20dbc242b98a3eb2c7972f3d138bdf7a6a0",
                },
            },
            ["2026.10.17.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "bf367f87337523825a1e2869f4b02ca9018fc3eb35318b45cd0178bb61d5428b",
                },
            },
            ["2026.10.16.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "f21cb8b0d95cff5b56fd1a3a21160a55ecb01d480a4bf0b091aa79ecbda58b2d",
                },
            },
            ["2026.10.16.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "b12d4752639bc14fc82a2251826562f51b4eb26340ba6c7d4fa02c4ed7fdf0ec",
                },
            },
            ["2026.10.16.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "2e0f68bfb36519bc8c0fd9c4e67ab294a26890b0b5cfd6ccd5e9cd1e12f58973",
                },
            },
            ["2026.10.11.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "1dab62023bb7d390394ee9188cf2f51bd7997a8e5541001c105af23ce3951bbc",
                },
            },
            ["2026.10.10.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "466cfad12a8050d10cfcedac2a9ebed6f810e56d913e515d795472d6652330bf",
                },
            },
            ["2026.10.10.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "9a230d6160463932cd6358b1c7e2f51a956d9ad33570e5c90369325564088bac",
                },
            },
            ["2026.10.8.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "4b58ccca598b2e7b11381208e160b1bf7ad37277707392f6f51195643d123d51",
                },
            },
            ["2026.10.5.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "0f879fa9bde4bb5d23629bbe3ef65e10411a7ae403c225dd0bff462935d4aa46",
                },
            },
            ["2026.10.5.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e02128a625fb7055db851f6c37372623ddec279934e2e3b13b4a3e0d3f0ca26b",
                },
            },
            ["2026.10.5.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "44d4919c6314bd62b2d791d5f168fc345e85ddfa0235725d7c2c7116ebeffa75",
                },
            },
            ["2026.10.3.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "9daade8aa6031130dd2b6dfeb4abe9796d9aebcdf857a774ce96923860afee33",
                },
            },
            ["2026.10.1.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "1f4806b2fd53bd77e890add878fa94b5f9d5a4130ad3a1ad5b8d9a4ef85a961d",
                },
            },
            ["2026.10.1.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c7d72077d6d5c3e6e09d30f92f9fa84d0541676c71b464e3e01a48bbcda96d83",
                },
            },
            ["2026.10.1.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "18eeea1ca5e5a21dbeed6b96f41a0e2a915110c964f0c7db6480ee1610833d82",
                },
            },
            ["2026.9.30.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "d72bdec6b42683db27dbd58586afc6445c6993f214e8d12f3b6f480d07af1c6c",
                },
            },
            ["2026.9.30.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "2f8bd4c8f8f4328dc2f0f7330c12908da8b2d0d346d8199c7503dec915299f9b",
                },
            },
            ["2026.9.29.5"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "ce6fa552a1790c12289705fe806efcc5f0dcb51c23ee3a8940ddeec0bc393599",
                },
            },
            ["2026.9.29.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "99612dd5ce8203e5a196970e7b6fa79e6b21dde3d01d8c56d90531e3f800bd68",
                },
            },
            ["2026.9.29.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "b24f20223b95b1036580e94f0561a42e66952a6300ed7ccd8fc2ba03cc6d9aad",
                },
            },
            ["2026.9.29.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "d7666508c387c36e09916c57ed6715d6376e565163da050ea29257bfc54f5e31",
                },
            },
            ["2026.9.29.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "032073f481bc14805858c80bcfda0ed9da64af1c3ca746746e85e12d5befd378",
                },
            },
            ["2026.9.28.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8d1dad057f30207fb4134d3ef5374597bc5fef2d69e8054ed26b4181073682b0",
                },
            },
            ["2026.9.28.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "191445350169d09d0a7ffef3aa5025cf818f39294764fb1352e558190c8a4bea",
                },
            },
            ["2026.9.28.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "f1125321afb062d8331bf0d1a21d03cb027df5db92b7d7cd1321815cd255ca89",
                },
            },
            ["2026.9.27.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "59dd8b828e746a19dd7da2cdd8dbf34a9a5c28e8ba45101d475b5b2f982f29c3",
                },
            },
            ["2026.9.26.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8ff2fd1d391e700f95dcc1e0155e727dd28052688f44d1d5184c0cefe7946b9a",
                },
            },
            ["2026.9.26.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "f5b43b5b51cd8d54a7f2fd23d32ca227cef4f37bfee34be09c9b4663ae8083a5",
                },
            },
            ["2026.9.25.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "0fdb1de4767dbbfbe9b3fadef3aa6269829cd841dda315bdeb4cffe4fcc5c841",
                },
            },
            ["2026.9.24.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "41cce4d8ef120b88e2374a359778b210b1be3cd6c5bdef9b0d04f235e1f210e8",
                },
            },
            ["2026.9.21.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "1d968144330a0a0d7b7765aa4fabeef0629d2820e0e1a55aa7442e30666e23e8",
                },
            },
            ["2026.9.21.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "20c8dcf2ddc074e6e686b3e64ad48e8f801307046fa6b6625c25b0be9787c26c",
                },
            },
            ["2026.9.21.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "5c66cc4100f15a086381e7afb8f3433cc1182dc33582a8e75f46a969c26f2df8",
                },
            },
            ["2026.9.20.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "745bb2eeddba51684244c359f88b4870788edbcb14fde6466a878c7ae323ca69",
                },
            },
            ["2026.9.18.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "ed21b8e54700a8b6068b647ebea92c1558e6d0b8261491934708997f99162d56",
                },
            },
            ["2026.9.18.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "f88da71a0b0354e47a4de6d95e334576fc93e48446b01d4356080435be6c7bec",
                },
            },
            ["2026.9.18.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "1025181ab0eb670b633632e1222d03c83113329e81fa3aa2a0a316d12900b2ba",
                },
            },
            ["2026.9.17.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c9afef9d7eb32a3a3379288286218b32296aba47d4fb6d3282cd96af13ba0287",
                },
            },
            ["2026.9.17.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e24cfa296fa0f8b539667df7ec2f9ebb6cd0600b6d21c776fed156732f04a051",
                },
            },
            ["2026.9.17.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "d7f6d74ce9e2d202c85d969660b41f98c48b47d1a7de758fe4fec870436b7644",
                },
            },
            ["2026.9.16.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "ffc0d3a8950d683fb41725e0cdc69e4a0fc1f0bff8aa7af57482ab57bc7a6bd7",
                },
            },
            ["2026.9.16.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6e32509d8f47e160f380ecebb09ae3f821fb02b5a9a37d39caffb190ec1452b6",
                },
            },
            ["2026.9.15.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "cd0f637b1eebb1d7bf4171a1ae718d2d6435e4c63994c76a7f924288c326d0f9",
                },
            },
            ["2026.9.15.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "683d44b39f925fefe680b8c0430bca3f943bbe11508bf89107beb633ad668af7",
                },
            },
            ["2026.9.14.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "959350fe27f7e12c681111ec76790e35d9c826bb5ba5e674eaea9ce65b9b58f0",
                },
            },
            ["2026.9.14.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "b7771493ec7f2e078ef8ac70a4d2c88c9b32155edeb79d992c8dddc8753aaee9",
                },
            },
            ["2026.9.14.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a19e73ae5803d2f2bfe8b7356a4e0e4f98aac762ce0295ed1166b81b9c21099f",
                },
            },
            ["2026.9.13.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "266dcab7686e3a7751c30cf3637f6b1ce41fa4785e675730152f4aa76776baac",
                },
            },
            ["2026.9.13.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "284fad7c7cb7d289d9deecce9bd786db18754058db479138f66d5fd6056cd13a",
                },
            },
            ["2026.9.12.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "0dd69c14f3581692a1b8b724380d0c6751cab224364972a2043ad2ffa6f1581d",
                },
            },
            ["2026.9.12.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "5f0aa0ef63e11421d426936c12d77d0ae6e9b45dc763a059aa9c0fad54978bef",
                },
            },
            ["2026.9.12.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6e844e7617b989247cf2c4b482b404370dd0569c3db91057bf144d740c152906",
                },
            },
            ["2026.9.11.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "2d17548dd2cc8b26e832c1ba7c000e0b592ad270b886fd073b2530b3834a41bb",
                },
            },
            ["2026.9.11.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "033922865026155ffb49546f1eae42064b7fadd0e1d8fb3b0fc280110025644f",
                },
            },
            ["2026.9.11.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "97b896254174bf495ddedc0e03bc8f10fd142fd368f208af80e081e2112dc28e",
                },
            },
            ["2026.9.11.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "22b7635c899c80d8f82ed4559feb0e56cf2ccee918180f16273089cc9beda026",
                },
            },
            ["2026.9.10.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "9dc90e875ddc9ee169c662c55dcb55374fedf5fcb088d073beb560ceef3babb6",
                },
            },
            ["2026.9.10.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "46def0372e5f05294a0e91c545cd69262d482c07a05c6a2f98f1d382ce44e39e",
                },
            },
            ["2026.9.9.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c0184e2ad29e582186704a6d4ad5f1df5e71607a33818c2c9765dbfc852d42e6",
                },
            },
            ["2026.9.8.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "88f6e281a15f0f93a20014f6c9d26ff922172d1af38e052e3ef50483ea3df33d",
                },
            },
            ["2026.9.7.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8b9da2054dad7941ae7d6ec3bf04f83d8b5891f3411f7c7bbc2c45c377fdc3de",
                },
            },
            ["2026.9.6.6"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a6728509bc1c1a9dca9f2c907099cacc47c562c620643427a454e2865e316fa0",
                },
            },
            ["2026.9.6.5"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "1777967cb9a21c7cb438e77bb27b6d899ab857a70ef96d87ee1e280b392201b2",
                },
            },
            ["2026.9.6.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "11bdb1cbb05316c0c1989f7d0f5362d380e6644d48052c750a47e25a99c7f960",
                },
            },
            ["2026.9.6.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "3507169de05131997aedb553ef8c933f098b7267d8d6639e11f51c4e736b361b",
                },
            },
            ["2026.9.6.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "2b4e40aa1294d931a43204a9a594b3234e6c641bc7a4f3f72e4111786d6c1b88",
                },
            },
            ["2026.9.6.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "5edf32ba5a2f17e264d31903c518feb584f28f532fdafe4570b01559bc3ea4e5",
                },
            },
            ["2026.9.5.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "f6e68607291d530ae606bc606c933ae744368cdb45211a4ab1031fe6b2194127",
                },
            },
            ["2026.9.5.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "9613f70cd7c958ded773548b77865fc6ba673e9adacc01fb51c0caf681dad2d7",
                },
            },
            ["2026.9.5.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "463b311e23723a818c5dbddaff6c47f085d081043da44226993486d9d6d42b8a",
                },
            },
            ["2026.9.5.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "37a8b1c1ea84964683fb268c8363f4661014a7ce236d299af1f9bb88fd1f6f8f",
                },
            },
            ["2026.9.4.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "9c0033e69e372539486588ff8775d849cb6d8326ef0fe419a547b4ce30055099",
                },
            },
            ["2026.9.4.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "734d08546cc3cb012698b4c4f39871e8687d2d5ba80357f02d915c010b24d01e",
                },
            },
            ["2026.9.4.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "ca6c9105f4c2530dc21c7f3d57e21176b8ac3a7ef6107ac07052e8a4d6d77c4f",
                },
            },
            ["2026.9.3.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "9969815c45ae7c712cb1cb3307bbe2cef150031d03281372de8fc840c1cdc361",
                },
            },
            ["2026.9.3.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e1e98cc63ecf6c43ded3eb1537f7c4195fa147bdc33a955f987234f380511a5b",
                },
            },
            ["2026.9.2.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "bdd989e8aa25c336bd2a1084efb8158945b40cc1cfc95b0a06628046ce2a3094",
                },
            },
            ["2026.9.1.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e98021e8f17393a653a500dd991890c135454bc31456f748e6079117e52883dc",
                },
            },
            ["2026.8.30.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a0c7c2f7ebc43d0611afcf465d0dc9530ad175db8026d23fb4b3754e35ba8910",
                },
            },
            ["2026.8.30.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6c9bc330d45cf12251e7d23c4aa61c72460dbb2a146f751efe0894e7b2082b94",
                },
            },
            ["2026.8.29.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "fff1d5a25ddf6791623356ad2d5c2f058e1185522a318d12adb8dc2f28dc4b3f",
                },
            },
            ["2026.8.28.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8cdf1551baed7fca4a1964bf94e8b467262f145267f3d215808c37fc57d57d7a",
                },
            },
            ["2026.8.28.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "afe13a9132209014a8f53c85839d8921f2b50fe311732805e93b90b079142bc6",
                },
            },
            ["2026.8.27.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "24304b445ad9e5c9e72690e09ce7987480be7b2be6518751ab2d56da1e15c04d",
                },
            },
            ["2026.8.27.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "665583e68b71e4d6cdd09b2c277239d757e158a6315baca61e792b701db64d4e",
                },
            },
            ["2026.8.26.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e1cf0a6e0834bfa83561bf778249e5887d3b39cc1b3293d3ee450196040e90eb",
                },
            },
            ["2026.8.26.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "2994b5a675089ce01919d72cf8f6726b04e6bf5dbf5232412e2c4ce4e4236427",
                },
            },
            ["2026.8.25.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "2e7c577478133585d41a1447adc9d9a5305446ce71293e4de9f416c209afd8e9",
                },
            },
            ["2026.8.25.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "033703812c375c9b21a06952d6fc1182226f2a6c7ceaf90ae092844af66272fc",
                },
            },
            ["2026.8.24.6"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6633771aa513ee8ab4502b12e7b937ef408a5649886cf97211283a5328ad954b",
                },
            },
            ["2026.8.24.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "84e53391a21220715c82478cd6d5d5e95688c549dc2d6e422728b1be0144b7d1",
                },
            },
            ["2026.8.24.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c0d997660cfba02496b9d022741f48fab6e2e38875c4fee2f450528732fb12ff",
                },
            },
            ["2026.8.24.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "af0c4faff1dae246ef7971960234653b02504ca49877d78e2a585f2e65173a81",
                },
            },
            ["2026.8.24.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a91ccb44b2c8f6251873e47b645e4ce0f28868a782bc2793d12e235c824b3e9e",
                },
            },
            ["2026.8.21.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "64849e860c9513d57f5ba590f20f213d243986592f4312586529ad45cdfe608c",
                },
            },
            ["2026.8.21.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "af3cbbcb62f629ba9f141422bb701822011804f9c9b4094590ae05ae2d3b7416",
                },
            },
            ["2026.8.21.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e9f7d8d157cd569c446c8f0ef4f1b6d0011f3c385dbb338c0252c7aa24d90c22",
                },
            },
            ["2026.8.20.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "1370a70c07caf3ba146710b744ef75e75ee5bc90c9b74ed0a3a562084870423a",
                },
            },
            ["2026.8.20.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "752414330615c18cefb902495ed0f9c90f4b2bf75582d1e6c94643ece78cdf7c",
                },
            },
            ["2026.8.20.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "164abf2cdd11688448067e38b9092b6c96eb432d6423baaff4f99eae9ec8269e",
                },
            },
            ["2026.8.19.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "b22961e77ade182d71ea7ca9b31e669e7ba6da8578a667f9d57dbb7d490aee41",
                },
            },
            ["2026.8.19.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "85693a47a65c1473f6bd34a0887ebbed048f3ae9af045714c3f25df10806fa84",
                },
            },
            ["2026.8.19.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e3090df6781d219f7137a2cdba615a62c9d5027bf8cabe88365c2d9fbb27d045",
                },
            },
            ["2026.8.19.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "7c6ed623a2e8892c5e089dde74b40a730c14480bf3a2e21217937ffc8d5a794b",
                },
            },
            ["2026.8.18.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "9a1f355b630531dd436dd9cca5cdbdb2c1a0ac3b163b094451089b90016329bb",
                },
            },
            ["2026.8.18.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "15b494e9eb5ad5a240546dd5c37ba58b96327f0b88ee3392ad726cd0b56e4329",
                },
            },
            ["2026.8.18.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "918b9abdc26553b6384d5507ec4b842f7dd8eef741011ad0ee89295b0b78e4b2",
                },
            },
            ["2026.8.17.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8f1ae2cf991ad14c0d21d019c6a0a2e2265449aa125c0e3c6392647822a077b9",
                },
            },
            ["2026.8.16.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "44824a8d631dffd1ee6e0d008337097fab569918cca38a0018b3662e80f28e2a",
                },
            },
            ["2026.8.16.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "5139db702d389af5d473a8dda95989242ec1b0805c2c710ae61332401181eb7f",
                },
            },
            ["2026.8.16.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c39642cb1b70dc32f76285702b3a3fdb95e8b51f22b3fb1e854236af69fca04c",
                },
            },
            ["2026.8.15.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "1b7ff80e73e830d7e40ae3d20fc7bd916a624d777d22ee43615b247e46274b75",
                },
            },
            ["2026.8.15.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "7bfaa4c69334220d9339503d36116ad83442758cc756691fa88be3d8238f3b79",
                },
            },
            ["2026.8.15.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a4567df55ae6602d3045ce0f0cd0ff7d2f5f3936e33797039d36fd539b9af6e9",
                },
            },
            ["2026.8.11.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "ace3d70954a0203b180ead39398c521e6ef483ead0654a0b42a5747f8a4377cf",
                },
            },
            ["2026.8.11.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c0747a2ebe4d6361ea90bb4964c9479f2d9acb13971f30e8ffd0b0268adacc8f",
                },
            },
            ["2026.8.11.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6434582a0153e9aaf1bdc224c4bc6b309588087d0acdc645ce13fbf478d995fc",
                },
            },
            ["2026.8.10.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "245db9d0d727f96620dd41ed11a488552b31510dd27b97f4b61fcf486668b55d",
                },
            },
            ["2026.8.10.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "1674ee9ff8df21f03fea26c2c65652fd3754315e94132562b2e0ecebdba7a6b3",
                },
            },
            ["2026.8.10.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "72eeb3c8c998becde8b15a5510754f870538c0f1debeb1de4dcd3bd7397f0472",
                },
            },
            ["2026.8.8.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "7d05662996f5ba1550fe2b1677ca80236d01dbf4c9f3e30d41f63d472b986f3a",
                },
            },
            ["2026.8.8.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c43eba6178296ad12a1c6218e775297a3ed0ee3cf762e91df1bdbfd1203054ed",
                },
            },
            ["2026.8.8.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "d9987aa8898db8a9a9c23bf51f21ceede16931007b1ca202f14680926c40190e",
                },
            },
            ["2026.8.8.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8c78110629ceda5f7a6714c247ce8adfc02242f26be5fa259f69e1140dbf8e9c",
                },
            },
            ["2026.8.7.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "7221a2f13ea6d6fbf2ff4f152108be53ce343e4c15022bb177e33fd05aeb71b4",
                },
            },
            ["2026.8.6.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "893365716f491e0bdfa126e2d49f52eca264ec10259587e12c97d53c113d0284",
                },
            },
            ["2026.8.6.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "1ac9c443775ca7b4065516d1ab297c07778f5479c57ea040aae9d0174b7541b5",
                },
            },
            ["2026.8.6.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "777232842ca2e3e6b2cd7a2cfa96763c45b4f1157e30a4d52d6f93b80d4027dd",
                },
            },
            ["2026.8.5.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "00255cb6156b8349e11c6e35758f3b031e131c0dbea21bd154c81e2ff6f34abc",
                },
            },
            ["2026.8.5.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "f4818a73054732439de1ee5851d888d4aecea0be975a9a171c86f37f6fb8dc32",
                },
            },
            ["2026.8.5.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a717de3de32c07d6484dfdf3efee76e212cfc57f405f3b9c43454622c8378ef0",
                },
            },
            ["2026.8.5.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e83c5daff99fb3a9eb72d8ba1f265bf81c64c920f909f066c2dd127b57690fb8",
                },
            },
            ["2026.8.4.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "157f4a30cc78518938b8a6110e0738d6899cb39fca1f5dce8a2b6d11b83806b4",
                },
            },
            ["2026.8.3.5"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "ff289c7abdc46a510e7677d40cc91c3db1471b063cbb20d2bb30f36728d57639",
                },
            },
            ["2026.8.3.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "9924e8f2b6afa1f78c27fdd46e8ebee812281f6a1e56e7dead15ce256efd2e28",
                },
            },
            ["2026.8.3.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "4c477842f179375333825fdd5335d5892502b71faaa88cbdf5ba2aee05eabb62",
                },
            },
            ["2026.8.3.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "aba5689de59fe9daadf056314c5f86cccdccba3333e3c7c9207b36031d2f3975",
                },
            },
            ["2026.8.3.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a32bd093089d4138a5e52fc988aba817f131064e5dab24e7ceed519cd7efa3d2",
                },
            },
            ["2026.8.2.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "0c2c455ccc5baddeed2cf96687d8410b352e2eaf91a0c023a52a66a6e8e2d8e6",
                },
            },
            ["2026.8.2.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "bffa6f6734a03211082e34c2e896eae69099be36a475a2726f0130bf3bc02963",
                },
            },
            ["2026.8.1.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "faa2e863bc730d55790a0ed370f7bddee6bef19451883993641bb17303994966",
                },
            },
            ["2026.7.31.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c06c4c8bf636e7fd2871036057154ac6c423238743c77035ed8cc167a04b2492",
                },
            },
            ["2026.7.30.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "1659be17b3f54c495c224179a570dd220fcfead25bbcda0c6279b20afa6a4e18",
                },
            },
            ["2026.7.30.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "23ffd00bba91094d86d5a3a19ffb005f84b62f0309020035feaf1e129e1df838",
                },
            },
            ["2026.7.29.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "343c7af35c58467740728bf1cfee8bce8dc7a37576fb6b1260f396d95ab8090e",
                },
            },
            ["2026.7.29.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "ab722f38fd486689d7e59a9e2a2a7990fce68e878049e3a48bf90d9e4c13cd04",
                },
            },
            ["2026.7.28.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6d9567222108dd3b5518a0e5af84797c8dc261f5e10bb429c31b31946e958ac1",
                },
            },
            ["2026.7.27.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "7f4e27ce06ac5c79aa2a8be335b3dc764b39cff1c8713b67bfa8ced757001dfe",
                },
            },
            ["0.0.109"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "327c8dabff0423bfc81c163989af1376ff8d456b9ce6bc5bf2e30805dd45c749",
                },
            },
            ["0.0.108"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "d561da44ea50040722f94105f490a52b52677089b8d7a9f44c95dbed003bc9d9",
                },
            },
            ["0.0.107"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "64bd83c494d4a34f7e28b889087e4057b480d92d6130d450ee8e2d3f04fc42ab",
                },
            },
            ["0.0.106"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "ce93233b9411825598d4d2f4a6b6210d3e79bdfdf17a6f24158929742527a76c",
                },
            },
            ["0.0.105"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "bba4e3cf6a0adc6ec7b19b90d195cb319eae6e93fa71ae6ae52686e61c5dd1fd",
                },
            },
            ["0.0.104"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6800ec884c23a1d5dd4dc896a11fa4adc34b7fd6dd3ae4a2b68d0bbbba460332",
                },
            },
            ["0.0.103"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "03b34975a1166c49c14aef54ac0bdaedd6ff20afcd2b3f156f070bd3289d456f",
                },
            },
            ["0.0.102"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "f90c506e8bc08f9688d3c42ce72c8f423978d1163e9e47a815fd10339ae3fec0",
                },
            },
            ["0.0.101"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8c6e2d433fe57b8ccaa43497b9cc57bb4b14e9d37e75e04e971e38f95c8f41f0",
                },
            },
            ["0.0.100"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "9aa16be7296137aea1efc0d8a692a9d184e9386cd4d3c312124be7ee3e741774",
                },
            },
            ["0.0.99"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "53174ec6092e7d542facb7c0891683b01a69a87440f90e7d9e77f2185232dfd9",
                },
            },
            ["0.0.98"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8da0407caf8075fa8cbf4ef12ae7ba8027a203b38d95d09c1d0d659d091d0450",
                },
            },
            ["0.0.97"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "adb0f2a5f5e7377b086387264e1b6d88d84ef6cada1c9790943492c8e94d1c03",
                },
            },
            ["0.0.96"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "30251bcd5201b912099380104091327e2acfbe3fad6ab6258a59f1fa2aa517cd",
                },
            },
            ["0.0.95"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "ccf753b958d3d1bc97b1f8430d2382f0f0b8ada2fcae0c89fc43ef719263d419",
                },
            },
            ["0.0.94"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "5cee6a962e4213c8e3861e2dd4efc9d19070c00fcc98e8fad96c65ef97e21f57",
                },
            },
            ["0.0.93"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a6d2d1ed6165574b00e5f68e1815c33aa6053e1a68b03b55e6de2f0097214a5d",
                },
            },
            ["0.0.92"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "13c50318469e87c1592c2a6167f34adbcbf64af8148dfa4ccf69d673fce9c4aa",
                },
            },
            ["0.0.91"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "d864cb4e8d025c82df0488842ffb5f25246aecf45e8ed144c23032d1610343a6",
                },
            },
            ["0.0.90"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "35e83e5212796e01223688af9704e23b0b87c42696d86cb3a44412954945f5f7",
                },
            },
            ["0.0.89"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "9299d94c93ba7ac601becae52c67c8fb60850f6993c870a79b872124e33cd4e4",
                },
            },
            ["0.0.88"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "7169166a0533cb756f7f9ec7dd63e9ce4cadbb16090d789c86298767ed5c7df1",
                },
            },
            ["0.0.87"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "4b85c5600e4ac1c26eb88feedcf50bdfd5bfbc8ce2d3993585a1cf98cb115f12",
                },
            },
            ["0.0.86"] = "XLINGS_RES",
            ["0.0.85"] = "XLINGS_RES",
            ["0.0.84"] = "XLINGS_RES",
            ["0.0.83"] = "XLINGS_RES",
            ["0.0.82"] = "XLINGS_RES",
            ["0.0.81"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a9678b69f39e536cd9bea861cca268956e04d1b573b6aa48ca4f193a218b28dd",
                },
            },
            ["0.0.80"] = "XLINGS_RES",
            ["0.0.79"] = "XLINGS_RES",
            ["0.0.78"] = "XLINGS_RES",
            ["0.0.77"] = "XLINGS_RES",
            ["0.0.76"] = "XLINGS_RES",
            ["0.0.75"] = "XLINGS_RES",
            ["0.0.74"] = "XLINGS_RES",
            ["0.0.73"] = "XLINGS_RES",
            ["0.0.72"] = "XLINGS_RES",
            ["0.0.70"] = "XLINGS_RES",
            ["0.0.68"] = "XLINGS_RES",
            ["0.0.67"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8b851022a02f80062c3a4c752828d6c78a7be777e91a42287434219f8f8c8802",
                },
            },
            ["0.0.66"] = "XLINGS_RES",
            ["0.0.65"] = "XLINGS_RES",
            ["0.0.64"] = "XLINGS_RES",
            ["0.0.63"] = "XLINGS_RES",
            ["0.0.62"] = "XLINGS_RES",
            ["0.0.61"] = "XLINGS_RES",
            ["0.0.60"] = "XLINGS_RES",
            ["0.0.59"] = "XLINGS_RES",
            ["0.0.58"] = "XLINGS_RES",
            ["0.0.57"] = "XLINGS_RES",
            ["0.0.56"] = "XLINGS_RES",
            ["0.0.55"] = "XLINGS_RES",
            ["0.0.54"] = "XLINGS_RES",
            ["0.0.53"] = "XLINGS_RES",
            ["0.0.52"] = "XLINGS_RES",
            ["0.0.51"] = "XLINGS_RES",
            ["0.0.50"] = "XLINGS_RES",
            ["0.0.49"] = "XLINGS_RES",
            ["0.0.48"] = "XLINGS_RES",
            ["0.0.46"] = "XLINGS_RES",
            ["0.0.45"] = "XLINGS_RES",
            ["0.0.44"] = "XLINGS_RES",
            ["0.0.43"] = "XLINGS_RES",
            ["0.0.42"] = "XLINGS_RES",
            ["0.0.41"] = "XLINGS_RES",
            ["0.0.38"] = "XLINGS_RES",
            ["0.0.37"] = "XLINGS_RES",
            ["0.0.36"] = "XLINGS_RES",
            ["0.0.35"] = "XLINGS_RES",
            ["0.0.34"] = "XLINGS_RES",
            ["0.0.33"] = "XLINGS_RES",
            ["0.0.31"] = "XLINGS_RES",
            ["0.0.30"] = "XLINGS_RES",
            ["0.0.29"] = "XLINGS_RES",
            ["0.0.28"] = "XLINGS_RES",
            ["0.0.27"] = "XLINGS_RES",
            ["0.0.26"] = "XLINGS_RES",
            ["0.0.25"] = "XLINGS_RES",
            ["0.0.24"] = "XLINGS_RES",
            ["0.0.22"] = "XLINGS_RES",
            ["0.0.21"] = "XLINGS_RES",
            ["0.0.20"] = "XLINGS_RES",
            ["0.0.19"] = "XLINGS_RES",
            ["0.0.17"] = "XLINGS_RES",
            ["0.0.16"] = "XLINGS_RES",
            ["2026.10.24.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.24.1/mcpp-2026.10.24.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.24.1/mcpp-2026.10.24.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "2c1ff6d186797815ccbafbdbfd85cbca8b247e17845f331db670636b80269e74",
                },
            },
            ["2026.10.26.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.26.1/mcpp-2026.10.26.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.26.1/mcpp-2026.10.26.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "2c1076219fae17f4bedd83e9d563335dad2f88ab77df790df85382a5865c0dc2",
                },
            },
            ["2026.10.26.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.26.2/mcpp-2026.10.26.2-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.26.2/mcpp-2026.10.26.2-macosx-arm64.tar.gz",
                    },
                    sha256 = "33153a79f6972e82844b4d05cba2f6d75eb4d593e260618436066b4057572659",
                },
            },
            ["2026.10.27.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.27.1/mcpp-2026.10.27.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.27.1/mcpp-2026.10.27.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "a415078f5594ea8e90522e0528d8ef2c5cd3aaeb89597cdada914f661e820676",
                },
            },
            ["2026.10.28.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.28.1/mcpp-2026.10.28.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.28.1/mcpp-2026.10.28.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "989cfcfec0379419a97d50e031a6b6ef5dcc13dabff806b636b3c1b672e453d3",
                },
            },
            ["2026.10.29.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.29.1/mcpp-2026.10.29.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.29.1/mcpp-2026.10.29.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "6ec88bc50d5911afa0e612864479b1c139c7925b22bdefb27dcbf84d703684ee",
                },
            },
            ["2026.10.30.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.30.1/mcpp-2026.10.30.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.30.1/mcpp-2026.10.30.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "cc77c097e1b51db41719ca1e8f6e5dbb5e58d5a02e5f6cb68d1c74ceec7f73ae",
                },
            },
            ["2026.10.31.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.31.1/mcpp-2026.10.31.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.31.1/mcpp-2026.10.31.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "76337af14a0b1c3821d9e6e5f7bc8f2c1a17482643379b046f0f0d1a2d7a42ba",
                },
            },
            ["2026.10.31.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.31.2/mcpp-2026.10.31.2-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.31.2/mcpp-2026.10.31.2-macosx-arm64.tar.gz",
                    },
                    sha256 = "44e5ebd72da0a1e200b50f65bdc7cfa754fbc573f1b280a8219c250858019869",
                },
            },
            ["2026.10.31.3"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.31.3/mcpp-2026.10.31.3-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.31.3/mcpp-2026.10.31.3-macosx-arm64.tar.gz",
                    },
                    sha256 = "2307d5debacef292f113976d566d6ed11fe627ce7c55a8f7f7e833b54d488540",
                },
            },
            ["2026.11.2.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.2.1/mcpp-2026.11.2.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.2.1/mcpp-2026.11.2.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "d44b18f1c20301ce1d22411571352b3b73a3349ea75213c1b2b669851dad2e6a",
                },
            },
            ["2026.11.2.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.2.2/mcpp-2026.11.2.2-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.2.2/mcpp-2026.11.2.2-macosx-arm64.tar.gz",
                    },
                    sha256 = "292175f604a9092f08984807d70fa6f0fa06bff97f0348781deb68ae97a13f52",
                },
            },
            ["2026.11.3.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.3.1/mcpp-2026.11.3.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.3.1/mcpp-2026.11.3.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "75c7ad910a080c9ee75b56b29408879e8e1031745dc67050036d1dadd70b61d2",
                },
            },
            ["2026.11.5.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.5.1/mcpp-2026.11.5.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.5.1/mcpp-2026.11.5.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "2cc06d581ef4cddc0a21b9d0448f73739995245d8e215b98291aad963ac39059",
                },
            },
            ["2026.11.7.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.7.1/mcpp-2026.11.7.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.7.1/mcpp-2026.11.7.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "5cda1bff8ec323a8c0ac85051533a75c437daa6516f00682d316821b49b26f7b",
                },
            },
            ["2026.11.7.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.7.2/mcpp-2026.11.7.2-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.7.2/mcpp-2026.11.7.2-macosx-arm64.tar.gz",
                    },
                    sha256 = "ac36338af8cc5f78aa74e1c81d0258a7f0b271e0b713acdfffbbf2c6d5e07fb7",
                },
            },
            ["2026.11.8.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.8.1/mcpp-2026.11.8.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.8.1/mcpp-2026.11.8.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "9a12ed888d4f9c4bdc20d2dac383df453a0f46d1cbecf79496668c2846cd6bdd",
                },
            },
            ["2026.11.9.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.9.1/mcpp-2026.11.9.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.9.1/mcpp-2026.11.9.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "d4ab20cc68ac4c291f280fc566c2bebf80e3c79adf12416b5803885f9a5ac048",
                },
            },
            ["2026.11.10.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.10.1/mcpp-2026.11.10.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.10.1/mcpp-2026.11.10.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "2f30b161f7ac0e68444f78db63bccfd4bec6a038807f6e7a6f3d71b645b9e9f9",
                },
            },
            ["2026.11.10.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.10.2/mcpp-2026.11.10.2-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.10.2/mcpp-2026.11.10.2-macosx-arm64.tar.gz",
                    },
                    sha256 = "4d2121d112de8590af351b4f8b13ede99937e65396747073d9979aa35876d040",
                },
            },
            ["2026.11.12.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.12.1/mcpp-2026.11.12.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.12.1/mcpp-2026.11.12.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "b6eb70d0a51033b9ddb66d148cf16956f353aac42994ba4577cad959ade7c006",
                },
            },
            ["2026.11.13.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.13.1/mcpp-2026.11.13.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.13.1/mcpp-2026.11.13.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "fab1b49d69ae394d3742c6faffdccd3c8ea041c9862e52719f553420832a0533",
                },
            },
            ["2026.11.14.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.14.1/mcpp-2026.11.14.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.14.1/mcpp-2026.11.14.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "c4b663fcce2f90fae3d052f0c8e701f18b1a4a3e7116fc01d598147c35282343",
                },
            },
            ["2026.11.15.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.15.1/mcpp-2026.11.15.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.15.1/mcpp-2026.11.15.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "e4c36d012583cbd41cef41b37290c2f56739ccb4b92edd56a3b98c8a566c8444",
                },
            },
            ["2026.11.16.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.16.1/mcpp-2026.11.16.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.16.1/mcpp-2026.11.16.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "c12526e82134b9add825624555ddca7f5838cf10d99e5a5a4ad40ee3a9dcff96",
                },
            },
            ["2026.11.17.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.17.1/mcpp-2026.11.17.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.17.1/mcpp-2026.11.17.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "62c1c2021ea97c8d7aaac72037a20b0913a692b933f9b7d7607b95c989104bd0",
                },
            },
            ["2026.11.17.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.17.2/mcpp-2026.11.17.2-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.17.2/mcpp-2026.11.17.2-macosx-arm64.tar.gz",
                    },
                    sha256 = "bcd01e60f14b05c9789fd1fdd6d9ed5ad320ff77bf5e1a13e668767bc72a8836",
                },
            },
            ["2026.11.18.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.18.1/mcpp-2026.11.18.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.18.1/mcpp-2026.11.18.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "2e7771047db59a16604e1ac562034f9e4e81bf5bdab450449719c18bd77089b5",
                },
            },
            ["2026.11.19.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.19.1/mcpp-2026.11.19.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.19.1/mcpp-2026.11.19.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "a50141d4f0fe509501f88dd1879946a0539288698a84aa4246240537f8a41f80",
                },
            },
            ["2026.11.20.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.20.1/mcpp-2026.11.20.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.20.1/mcpp-2026.11.20.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "43f4fa908122d696c080094d097f87ad8395eab077f4345d0b599108b2bd19ff",
                },
            },
            ["2026.11.21.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.21.1/mcpp-2026.11.21.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.21.1/mcpp-2026.11.21.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "9d535e4f89dc63f58d122527b4441f46c52fe6b4d5b386f3672494b10c55a35d",
                },
            },
            ["2026.11.22.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.22.1/mcpp-2026.11.22.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.22.1/mcpp-2026.11.22.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "a1de66cdc9c2989eb4610176efed9af94e23f8e93f020a0840c295f692e3b41f",
                },
            },
            ["2026.11.23.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.23.1/mcpp-2026.11.23.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.23.1/mcpp-2026.11.23.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "053c880d01620d836ba81489a57fec41453496c888e2bf85b6c1a9f8d6246ce7",
                },
            },
            ["2026.11.24.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.24.1/mcpp-2026.11.24.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.24.1/mcpp-2026.11.24.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "97db05cbc774723189486cc523d2bac412799594d4ee1d25aa3f60b06f20335d",
                },
            },
            ["2026.11.26.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.26.1/mcpp-2026.11.26.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.26.1/mcpp-2026.11.26.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "99bfd16ce064055ab8b7c84e3c341fcb37d13c99615bd3888725484260c06f7c",
                },
            },
            ["2026.11.27.1"] = {
                -- 1: config() declares the completion protocol (no profile block).
                revision = 1,
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.27.1/mcpp-2026.11.27.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.27.1/mcpp-2026.11.27.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "7de9986721801a4efc881dc5a76a0fdac7aaec0e71e638fe1a03e392a82e696e",
                },
            },
            ["2026.12.4.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.4.1/mcpp-2026.12.4.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.4.1/mcpp-2026.12.4.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "fbd39aa2496c3b1e4a0c781f6dbc57bb3d7ea0a0d0ee8e629a159a34fdb2dfa5",
                },
            },
            ["2026.12.6.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.6.1/mcpp-2026.12.6.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.6.1/mcpp-2026.12.6.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "6db3a1c6a69e941ff7002f0907608cea89d03ba944cd17289f6262a10a5ae528",
                },
            },
            ["2026.12.6.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.6.2/mcpp-2026.12.6.2-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.6.2/mcpp-2026.12.6.2-macosx-arm64.tar.gz",
                    },
                    sha256 = "86204c58d1b3d5c585fb8d8c69c4180703477bdd88e5c48136e08b80f7272eaa",
                },
            },
            ["2026.12.7.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.7.1/mcpp-2026.12.7.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.7.1/mcpp-2026.12.7.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "f7292e27f3703aa8f23dfa625820d0fa235d97b4aa9e7a4b7f466d293f5a3346",
                },
            },
            ["2026.12.7.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.7.2/mcpp-2026.12.7.2-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.7.2/mcpp-2026.12.7.2-macosx-arm64.tar.gz",
                    },
                    sha256 = "627a56491b00009889736e85321acc509a4bf7eaf754b94715559503585c26fd",
                },
            },
            ["2026.12.9.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.9.1/mcpp-2026.12.9.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.9.1/mcpp-2026.12.9.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "5eab73a99f7b48805318b0a5a41cb91fc2999bb17d72929a813d1b7529b2fcc0",
                },
            },
            ["2026.12.12.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.12.1/mcpp-2026.12.12.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.12.1/mcpp-2026.12.12.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "1ab42421d2a511dc5520b3efda222ce64c01c8994affb386d047580600c595b8",
                },
            },
            ["2026.12.13.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.13.1/mcpp-2026.12.13.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.13.1/mcpp-2026.12.13.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "d2511b59a803f7e93b3728d45695f7fabce8c6e90c3de1fba1fca013a78006c1",
                },
            },
            ["2026.12.13.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.13.2/mcpp-2026.12.13.2-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.13.2/mcpp-2026.12.13.2-macosx-arm64.tar.gz",
                    },
                    sha256 = "8e00cb3b2bb0f62463df9e67b2a27c6c9c56ce26d1c79cc418f29b815e465704",
                },
            },
            ["2026.12.18.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.18.1/mcpp-2026.12.18.1-macosx-arm64.tar.gz",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.18.1/mcpp-2026.12.18.1-macosx-arm64.tar.gz",
                    },
                    sha256 = "b638e29cb49647fbe2bc4dee9b08115c7d8bab95fcc02251284614018e0d3803",
                },
            },
            ["2026.12.20.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.20.1/mcpp-2026.12.20.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.20.1/mcpp-2026.12.20.1.okb",
                    },
                    sha256 = "1271e5db78cc13a22f4dd3c945d88e4b8b6eeb3faaf1f6e6c1bb9281bb8591f5",
                },
            },
            ["2026.12.20.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.20.2/mcpp-2026.12.20.2.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.20.2/mcpp-2026.12.20.2.okb",
                    },
                    sha256 = "67fd7e5710d2bb3407fee631dcebd42344089fa2fc8792805a13adf07c5fb036",
                },
            },
            ["2026.12.22.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.22.1/mcpp-2026.12.22.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.22.1/mcpp-2026.12.22.1.okb",
                    },
                    sha256 = "64fc0b500fc6b1e100a65e33dce06c8cbcb835b8a9a7d4e9bceb3f93fa491524",
                },
            },
            ["2026.12.22.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.22.2/mcpp-2026.12.22.2.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.22.2/mcpp-2026.12.22.2.okb",
                    },
                    sha256 = "e2877c7d7229c548e69df7aab0dd0c91fbe8eab7a119a1eb796f7aab3aed9c5e",
                },
            },
            ["2026.12.22.3"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.22.3/mcpp-2026.12.22.3.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.22.3/mcpp-2026.12.22.3.okb",
                    },
                    sha256 = "533bb8c1462543c8d1d012dc07916bfae7e15feeb82efb1a27e3b7e34e45d00e",
                },
            },
            ["2026.12.24.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.24.1/mcpp-2026.12.24.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.24.1/mcpp-2026.12.24.1.okb",
                    },
                    sha256 = "9ec0b4bd93bf78f9630286dd1bbb390b4b23be238e7c198633ac84d1ca325db0",
                },
            },
            ["2026.12.26.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.26.1/mcpp-2026.12.26.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.26.1/mcpp-2026.12.26.1.okb",
                    },
                    sha256 = "4d7ecda251b0823ca6d476b2787a107a4cf2ff15d6f35f80c238968289f04779",
                },
            },
            ["2026.12.27.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.27.1/mcpp-2026.12.27.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.27.1/mcpp-2026.12.27.1.okb",
                    },
                    sha256 = "6286df2758b3947db9f64f3fe893558d098708480eb05ec00135a11f78c9cfdb",
                },
            },
            ["2026.12.27.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.27.2/mcpp-2026.12.27.2.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.27.2/mcpp-2026.12.27.2.okb",
                    },
                    sha256 = "256f31e9c70a006d3b70c9b5669708d4e0d55b8c7a0665bb235579c38f36596b",
                },
            },
            ["2026.12.27.3"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.27.3/mcpp-2026.12.27.3.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.27.3/mcpp-2026.12.27.3.okb",
                    },
                    sha256 = "ff3218ab0123631c9476a16f1d74e445f814a8cc7036fa17786cc82e52401552",
                },
            },
            ["2026.12.29.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.29.1/mcpp-2026.12.29.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.29.1/mcpp-2026.12.29.1.okb",
                    },
                    sha256 = "e19b5250d7c2e5de20f8d4a1e1cdde79219c3fbc0f18c91213007cd05d83b859",
                },
            },
            ["2026.12.29.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.29.2/mcpp-2026.12.29.2.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.29.2/mcpp-2026.12.29.2.okb",
                    },
                    sha256 = "521518dc553768c64fe6fd51af854c925c865aff899334905721a3340f707561",
                },
            },
            ["2026.12.31.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.31.1/mcpp-2026.12.31.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.31.1/mcpp-2026.12.31.1.okb",
                    },
                    sha256 = "0c6109fe3f7c34b4b2bc57c4def75c86a2a6aabed91edf34faa2a49e379e659d",
                },
            },
            ["2026.12.31.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.31.2/mcpp-2026.12.31.2.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.31.2/mcpp-2026.12.31.2.okb",
                    },
                    sha256 = "6a82f815148e0cad34046ca7633da6703ae191f34a3b3216d2314d1943d352b9",
                },
            },
        },
        windows = {
            -- res_versioned: version-bump bot tracks mcpp-community/mcpp releases
            -- and appends checked XLINGS_RES entries (see version-check.py).

            ["latest"] = { ref = "2026.12.31.2" },
            ["2026.10.21.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "6b6a29d1c4892295782ddb523d37f8b266ae720cc2d2d0276dc3031ebe0cd553",
                },
            },
            ["2026.10.19.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "b7244adcdc0661d003d15ad6c478516857af71704dab664aa6b4c747517a3b3b",
                },
            },
            ["2026.10.17.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "ed3f3ef28d6c54d1c1e26998794db6f0349cd1659b4212e091c8b982c1c4851e",
                },
            },
            ["2026.10.16.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "a2dcee0398dd9e349ecfd5562b7b9b0ce3c0751f4b60c005272445f10d80dae5",
                },
            },
            ["2026.10.16.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "962bdf906727c7435b9557a6044146500c0906788aa54f83cd2ff0968ec08d07",
                },
            },
            ["2026.10.16.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "50fa39e24c463caf51022997cce463d8c6ef740075bef733323027f720642408",
                },
            },
            ["2026.10.11.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "474066ed019effe6a9f0162f9ffbef326a5c0c5b21c414e3c423eca85ff03e64",
                },
            },
            ["2026.10.10.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "ff3384325a5dc2f903bcd591ae971a1e1b501f485e55b3245953ae4f9f08a340",
                },
            },
            ["2026.10.10.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "326cfc735ef836ce4287f6b4da121c43aa5ef7d971ef21c467766f358d762496",
                },
            },
            ["2026.10.8.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "490a9b4be996843cc426d16998674f1c5cbc7f06158b927cfbe930b19a709627",
                },
            },
            ["2026.10.5.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "52d61cb6a54cdc205f59e6010e5789da8b7ed298e4367dccb7b7fdf29ede51eb",
                },
            },
            ["2026.10.5.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "6fc4dd258f57ee2709b615d72082b2ae32c1a4b8d24556322beb54951616c0ea",
                },
            },
            ["2026.10.5.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "fd3f45c2a779b25d61051999e27879425bf077a133ac72f3a6e2a918563c99ad",
                },
            },
            ["2026.10.3.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "1810a1bf0f538962782123b9fce3e096935c15067267b308ead670e230933e34",
                },
            },
            ["2026.10.1.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "5378c894fe3b5583cc1baa6e0d1b5a222f180c936497da1aede470caff21a58d",
                },
            },
            ["2026.10.1.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "4ac04330bd05c963109fff1fc6c01395edab8960cef0cf5257178fcd4fb2ef4f",
                },
            },
            ["2026.10.1.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "84cbad824eee4015bae376352d3c4d147d4feb4a08a64504581201a816eeafdb",
                },
            },
            ["2026.9.30.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "360721f20b543250cd56631c28ae3a1890b35dd5953cfe7a0be11858f0fcd21f",
                },
            },
            ["2026.9.30.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "c8ae709dbbac52b73ad182f584944e54f3435d8e60a38d6931e091e723bfe3f7",
                },
            },
            ["2026.9.29.5"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "d7b909669ffd14c94016ff17ccb3c7ae9c571647e661d6e9ae083509679880eb",
                },
            },
            ["2026.9.29.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "5039f3f287ca55ec99deed8bf4abd9ced80acf4d514943dfbc2103de0cf062d1",
                },
            },
            ["2026.9.29.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "95d1660297e0c563466b6d7077c7c1d8357d6336555aa4c1f28d28e67732dcd0",
                },
            },
            ["2026.9.29.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "626da708a625671259b6a4e4c1965f4e6eab025ac52d99a3949c0540806129d1",
                },
            },
            ["2026.9.29.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "c2078ed768994ec3945f3549d815af2c68a4a5ec70d1b4f7ab5ba4e74434bb74",
                },
            },
            ["2026.9.28.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "6e5ecdf7f4a82ea8e3a558c3c77aa853d7ec91bf29205c653cefb14fe4d315a9",
                },
            },
            ["2026.9.28.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "40fbf8f2661ce279aebb635ac4768ea907c959dc86f9f2a72edc93f6f1f299ff",
                },
            },
            ["2026.9.28.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "84c5dc1f1ce37aa49c9b45cd87e1b7a6400e65a102b9e5bc117219c7212af28d",
                },
            },
            ["2026.9.27.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "c928bd5267e82d6e0d8e8831c5f05fbf29d75a055df5911144b5c0a79c9c57ee",
                },
            },
            ["2026.9.26.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "7156b7e6ee54d7413a0cae26cf5dc924ed5caf15679234bc62914a0f6334641d",
                },
            },
            ["2026.9.26.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "ca83c3dd545dfd6f96b90109350be3f618274e25a086a2a86534303c79366d5e",
                },
            },
            ["2026.9.25.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "829c435a3197a54de29ccf7df8aba0fcef574ca595919e5d344f621a98f35e83",
                },
            },
            ["2026.9.24.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "b9d47908e87d00ac4db14fd7688de0e0a81fb1c654ac77bfc1f25a6880471489",
                },
            },
            ["2026.9.21.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "2c3b08b857ac8a5cca6807d240bf46becd161dbbf22a454fd2dfb739844b8bbc",
                },
            },
            ["2026.9.21.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "3aded401308f3bf9fd09d34595b41aa0a920133ceeae502f4e15422c5daa2094",
                },
            },
            ["2026.9.21.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "535545a51523bbb23ab5ea8087addd8bfea18fe03dc35479307a8051e02c3c6a",
                },
            },
            ["2026.9.20.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "8b3f62d5695b50aee3a99079f83e126757b9df689673e03ec4f82339ecf760b1",
                },
            },
            ["2026.9.18.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "d8ff25f7cb02ac318620d1b3689e1e8c358047c1aa90d77c1809d54aa1414f49",
                },
            },
            ["2026.9.18.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "45d61428a6d5386067ebc685a970578a10056af1a896919dabb3dce993f7fa2a",
                },
            },
            ["2026.9.18.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "6218d84a8d2a227daf26888e73040c9e301c159187ddb3e290f32962e934ce0f",
                },
            },
            ["2026.9.17.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "b8aa19b92dbe98b62641b7c0d9149f4b3e834cff9483f3019416697fd7dfcf97",
                },
            },
            ["2026.9.17.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "e8dc7fd502599ad85e370888c6d431632308e8c73d30954c1765763e62827796",
                },
            },
            ["2026.9.17.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "ee01f50275d7134302172e275f46897956f4ff659e21327c88e2f313a44ab1b0",
                },
            },
            ["2026.9.16.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "c62c74594b2a17f8b42a63769cd5ff584aa742476d9bc9123fd7fa6f55ed73a9",
                },
            },
            ["2026.9.16.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "0e98ab0ecb648e6525ac6718e077896b8ce6ebbf7fa87a99419f859bb91cdcbe",
                },
            },
            ["2026.9.15.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "839d597e23365edf9e388513cd00d3b52da32dd779ce1d8b053e8f95c04e5592",
                },
            },
            ["2026.9.15.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "1f29be90dfae19e0c3697ab105a4658a48fbe694906902fe840da281f602b5f7",
                },
            },
            ["2026.9.14.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "e5b1008188882533d5cfe6c4649931db10922eb88af32fad323499c5b7d3693c",
                },
            },
            ["2026.9.14.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "11e667ddc1354245132bc0cdf197781e17b203756a10b55c7f6ab22b21c8e6fa",
                },
            },
            ["2026.9.14.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "80d9f88f2850e32865b0d86e84e8492690bf2d8c2536303ca08bfe978cf728bf",
                },
            },
            ["2026.9.13.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "1640273b873490f43eacba5afadd4d1a770df21b60d82d0273b0544347633a0c",
                },
            },
            ["2026.9.13.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "9472e87507caab9dbc5ef4655a2cf04b16d78f64188a11666c0ce31e6a17471e",
                },
            },
            ["2026.9.12.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "7938fb9d6431c59199a0cbcdf142f97571d4ebd73219f610d7a32d1e1084287e",
                },
            },
            ["2026.9.12.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "ad3aed0093c802dcb79c661f31f66a891faf646b16f256d58158e2a1963a6e5f",
                },
            },
            ["2026.9.12.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "d1e00a3ecd59568ec800932e3b3a3666f52ee2e8e53e25e69540bb859cd411f1",
                },
            },
            ["2026.9.11.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "5d2c8b1f27612a72db41bc85d9b6f2b8dfe361787fb3d5ba65be7b0179c298c6",
                },
            },
            ["2026.9.11.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "4cf58061889754f0c4af835a1b6b0d16297c65d9af5de7c0ef9b97eb9103608a",
                },
            },
            ["2026.9.11.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "1c0da6415c678f74915d38ea4dbc0765ba2eec692ddc547a4b41a24b644b8061",
                },
            },
            ["2026.9.11.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "ca46b1dadf674b4e8aa183f84832631119d36eae6807f1996b9f940c4c890ad0",
                },
            },
            ["2026.9.10.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "692f91c0065ecb9633e4bfdc50b7c5106acc24bd8b5e27653dd55123a85b43f0",
                },
            },
            ["2026.9.10.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "83878c5378a0836068288626a153abbdabc8c36b1acd9a98cef2d7b7ccddb7a2",
                },
            },
            ["2026.9.9.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "2397d382ece9f1044869e7849a2ad04ec3057d3d176656538f92e797b9a20081",
                },
            },
            ["2026.9.8.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "b1da66d1208edefe00dfadda574e4917eec7db3b9d5ce1bcdd5273d2a106699b",
                },
            },
            ["2026.9.7.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "6c96df8b90504d489b42cd917b96038d746408c734060b1f59a6c258171bcf13",
                },
            },
            ["2026.9.6.6"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "5eeea592777419eb87d4e8ff77d898fdbe24e366b56ed2abf0babdf002eccfcb",
                },
            },
            ["2026.9.6.5"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "1a030c25be717104af216c2f13d629b15ce3373a7443fb4ffb7e69e3b2d16298",
                },
            },
            ["2026.9.6.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "34205f3b9971a544002826a3c5dfe90414502c592d58476c55b40b581894126a",
                },
            },
            ["2026.9.6.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "87cb7ff1af654b64591d0c0186dfd140d90ee590fa011e95fb471fcb93fa19c3",
                },
            },
            ["2026.9.6.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "b975c86eadf2856306655e50e25a107e87fa470b0567fd2a548274de2c5be474",
                },
            },
            ["2026.9.6.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "45051eec58f47cd7551bed84eea00ce2f6a170784031bc069199c981dc31a76f",
                },
            },
            ["2026.9.5.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "47048b34112642ecb2d874cbbd68eb980eae2917601efdf954fa09c3ab6706f7",
                },
            },
            ["2026.9.5.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "38d8a5897acf2452c502c2467c8d8ec551a0aac55055bd8a4161717318bb202a",
                },
            },
            ["2026.9.5.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "aaad95254b138edd44b9e5084d68048c94e9e843e8e925a31d4c590aed0565f5",
                },
            },
            ["2026.9.5.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "fab242d0747c4ff8ddd69dd7354389a293919a5c426dc9e11ea5fcb856a02e9d",
                },
            },
            ["2026.9.4.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "5989cf7e12a822d94cc06c9788ddaa8c1a79a174aa5792346a160b1fff2785de",
                },
            },
            ["2026.9.4.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "009fd9c386956a38b9cda183227aacad2b01da946f3a5ea403f83471787a6d5b",
                },
            },
            ["2026.9.4.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "d9e1f1338d3383c7cbaaeb9998c70a8360992d95d13267c51c18f063973fdd5a",
                },
            },
            ["2026.9.3.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "d865929d82fe2f3ceb80e846f43bc43911a71f25e0546d2aae19c32fc29332db",
                },
            },
            ["2026.9.3.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "80dbc1bbfdc623194913132c662b93d4ad55280f7f497c21dd7677eecc542a5b",
                },
            },
            ["2026.9.2.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "1703434f0b47b43448e291e01b423ab27d3bffe3942e97a6aeea5fc720e938bb",
                },
            },
            ["2026.9.1.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "49057908ae8b95082f1155c3fc24e66ff1520b281c4a4d5eb82dccb9facbb3c0",
                },
            },
            ["2026.8.30.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "ab8e43e827bff876044d2084d3e5d470d460d1f5a084ae0484c846685dcfd663",
                },
            },
            ["2026.8.30.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "6ed4853fafd8e1431cbe324847cdede731f68d74d24522b94703e46963c4d984",
                },
            },
            ["2026.8.29.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "c6e3701c8484b0adde7eb91d97c381b216df53055c8889f92baa6783cc5d508b",
                },
            },
            ["2026.8.28.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "6a713553e86548e2f61e5791b3cfc08999aed86e29dcfd071fba6fab7d5ee377",
                },
            },
            ["2026.8.28.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "48fe0abdd939a7f114e2da8bc6115972d9e4e49e2aac2249454059694ffec660",
                },
            },
            ["2026.8.27.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "c9b575650e33a53662ed2ba9c6aa14f11e354e2b76b7c181b01bf9a369ad3a01",
                },
            },
            ["2026.8.27.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "1876bbc4715e7dcbd69c82ce07131fdd44b9aca5cc417952be68ac90e23a4c01",
                },
            },
            ["2026.8.26.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "93907c34e9d5a69e5975bee2b4d207e046f9ce958dd8576c3d1d84b5b7294d11",
                },
            },
            ["2026.8.26.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "fae278b4a67ba1d1ba2f3643b4a260ed02316b00201c353239a6b5f5f932a1e7",
                },
            },
            ["2026.8.25.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "26c0393df64d28eb656f67692fb99d7a7ddeec1cfeec56f93373e7f9b35ebcfa",
                },
            },
            ["2026.8.25.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "d81f172daa2e32e08ae3939821909a335077c5e0eab91676dee328ef22dc8b80",
                },
            },
            ["2026.8.24.6"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "a58a9845bbb78c6c899b3bbc2d564633780c518e448c0846d9f44705315271ba",
                },
            },
            ["2026.8.24.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "f9331cd0b266617db43a055c041649a3b70dd86465bbd2a74afae9e66c092759",
                },
            },
            ["2026.8.24.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "94fa911f75f2f589b19d75e7f4ccffc4f33ae6fad828d33300b718f7050a2cbf",
                },
            },
            ["2026.8.24.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "aba5fed969e0556b80acff0b54dcab15500d61e094e718a1dc9204eeb29524ad",
                },
            },
            ["2026.8.24.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "cf02602b3ea8b5084d4454d54395daf360503088df86097eee87309f1ca19330",
                },
            },
            ["2026.8.21.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "56adc7d94d6e640854faafea10e95d105dbd67672c32773a1924212a8fb76f5d",
                },
            },
            ["2026.8.21.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "18d7c4c023cdfa57d3fa47e65bdfff178e2f56ffd9eded6ebeaa17fdfeef3e53",
                },
            },
            ["2026.8.21.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "7ef1c8fe8fc2da58fe158704cfdf3bbd791b7b9201880e659b18ab83fcc98751",
                },
            },
            ["2026.8.20.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "c193bb7d48b38a74f80557ad248eb458119bea5567b2f7f5737a36a24337f9f2",
                },
            },
            ["2026.8.20.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "af5e8270d0e7d0de526076a792ebe31c9ed7212d4e124ffd036c7ce72d7a5c6f",
                },
            },
            ["2026.8.20.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "282d526d1af3c9c2d5f60fa25613ae4637d856e33c099600f79367794a0d4cd2",
                },
            },
            ["2026.8.19.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "7907b70157f96a12bbcc129bab8336fd8a9747f0a9acbbde323c6fa63ee42552",
                },
            },
            ["2026.8.19.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "693e11241982dd2d9d8ea965e629ec37afeab4b05ecb2d79e46b8853f446648a",
                },
            },
            ["2026.8.19.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "1e146af8046292d2f751dc894911be8df02e320804cdd68194637c98a2c7cf80",
                },
            },
            ["2026.8.19.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "e329668f50c984af22b4c6e484719511a9e1b1dbfee5634c07e73173b0acbf2b",
                },
            },
            ["2026.8.18.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "df4161ea53f84d08abb9cf3bbf751d642eada102a437d56e3cbe984e10bec767",
                },
            },
            ["2026.8.18.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "df4cfcbfe255c4d13ae88d0f61fcee2c75c4736878bea69ad349614d732eeb21",
                },
            },
            ["2026.8.18.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "a04a443f54ba3e51733086878d898ed31ccff09782d6cbbe4a63434fe2eda997",
                },
            },
            ["2026.8.17.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "35520f09b4c87d855711e172390ea0ecd0a7fd58c739e9a17d329d0fb6335c08",
                },
            },
            ["2026.8.16.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "1ceca92e3254d28ab97492ebf1a2ef36fa368f0b8fb87f7cdc8855453c093e81",
                },
            },
            ["2026.8.16.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "02ec6166f1ed68d4a380e98dfc01a93f516149a51ceb74bae2c00b33e93c0098",
                },
            },
            ["2026.8.16.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "e7144882fb003f3f73dc2200f36dc29e62caa7c83561860ba7ad10fe328132c1",
                },
            },
            ["2026.8.15.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "bc930213b9617207ac8914b60eac17c0aae0f1730aea4e44e9e96d82cb7378fd",
                },
            },
            ["2026.8.15.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "022073c07a9b46c8b5768d4a6e1dfbf3cd1d8bbe66730fd4c6a055226ef6c2aa",
                },
            },
            ["2026.8.15.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "d6b6ee094851b7c29c9befc8a354ca7be69ae33851af89c1933645c09a455b83",
                },
            },
            ["2026.8.11.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "4d26cf28b3ddee85794e4180c573fb733aaa5d1e74b82acd6fd0f3b4287f5151",
                },
            },
            ["2026.8.11.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "ac6baab0728274f173ba24ca292c96d7fec0c511b85987a6faea2cad0d568322",
                },
            },
            ["2026.8.11.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "63e5a0a4dbfff8a9d25352473405d648b4acab35fd2daa128af40d521773a54c",
                },
            },
            ["2026.8.10.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "51581b307f01395ffe6c5eb5e4a88166ed90f43eca56badff52330e11d9f8da9",
                },
            },
            ["2026.8.10.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "f6192bfc7d7e288292609456f14f80aa9b25b0bc488bd5937e50b6b6023640fa",
                },
            },
            ["2026.8.10.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "de04a0330d533fccf86e842703d851421de1c2ddf058a7cf6606bea463b9df31",
                },
            },
            ["2026.8.8.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "e0a6ad7b39dabb85bb97d2e989b3c50010f370c0594aeaeecf21b93b3f0760d3",
                },
            },
            ["2026.8.8.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "f8ba3571e2211ec176095cd04e236689f321c40b58116190b168f7f558d9a716",
                },
            },
            ["2026.8.8.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "4e606da2906a5d537b5b9a7969f508c0d1f569da4a7cbb053b896b1f80320979",
                },
            },
            ["2026.8.8.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "e8e7f87cb1f5bc84d50002119d1479a4c79abdf4c7d5b3c7044fa0e0d439b928",
                },
            },
            ["2026.8.7.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "85279387d5ab3c35f711d9d3eb74f4c02e549110c3c9a9f22847353347355432",
                },
            },
            ["2026.8.6.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "b1b502196d26dc73dd1f47fc0e640f3b696da43c83617642d7012fd1472609b4",
                },
            },
            ["2026.8.6.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "1647dfc6cae398763e6e41b015fd4d065a775aaf06dbd13ff2ee783fa12c0483",
                },
            },
            ["2026.8.6.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "d8f184c191f2542ad635a2c5dbe4d48cc93d6e4fe235f5a1f72e7ca4d7c6f19d",
                },
            },
            ["2026.8.5.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "ec6b32c7ab2696e812d38af844c20bcd9eb13f2946b330d09d70af33afb23623",
                },
            },
            ["2026.8.5.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "baf0842c71b9695cb8e1f3c33814333eff72ef370fe1d876b044e5c8536f352f",
                },
            },
            ["2026.8.5.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "d5bf02707750ca35ec3d30c5e6ded366e90618ffa6010e95c4d806945fe0bd03",
                },
            },
            ["2026.8.5.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "5ca8dc09a4e658c09c6c07c1316fde1f6c9ce155387f42e82b0314d389488f55",
                },
            },
            ["2026.8.4.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "cf213c058c673890621bdf3c44b3cc44783a30880c167fe09af4e9f5e697a2ab",
                },
            },
            ["2026.8.3.5"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "2c12b5ac04da27f465f72e77683c419700cfa517e507a9bd77ee34da2e00ba09",
                },
            },
            ["2026.8.3.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "fb10235480d422af9a0b74f52f5a72216a735a70367e9ca3be0a870722311882",
                },
            },
            ["2026.8.3.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "222cadb7cb9b2b9e62f467ac1668be93d0479a8bcfd848d82563f1aa1d28eb6c",
                },
            },
            ["2026.8.3.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "c7f4f07069a1a1d69011b975abd0b0ecf7aec8111e04e3e4e09234a3640de699",
                },
            },
            ["2026.8.3.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "aa57895b9cd676bd6340c6f51eb020677a7c3d5073327c8f352cb025ddb63c83",
                },
            },
            ["2026.8.2.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "5719084114c6b167fc3e71eaeae8f932416de9570618754d96dffc5ec5125afd",
                },
            },
            ["2026.8.2.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "1a2cd4466c62562c9920a2eac85907312de6c2f56aa9de3876586257db5034e0",
                },
            },
            ["2026.8.1.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "e81bb4250d7c5e803b43872146cbfd86a7020a17182560b9beba7b8ae1a6f22c",
                },
            },
            ["2026.7.31.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "6863df0b04cd1163c02dc60d4d57d467c2555216fdbe8171d45da60ff8a73f90",
                },
            },
            ["2026.7.30.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "32825bcc4c9778fbc434647d28d6f4cf27c360462d50083949360fb0e3e196a7",
                },
            },
            ["2026.7.30.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "1ee8b5d76cc12972b56ba99197f373986d01e06abe69f7b66bbfb3f3cf84f78e",
                },
            },
            ["2026.7.29.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "fc7b6c93079d89808b48336ca728dfb397e2ce7267b1b50ad672a7b9e8b081f4",
                },
            },
            ["2026.7.29.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "ba13855922fc3a618a53c2ef6cbf8fe54bca452ee2e506adc70b152fb2f792d4",
                },
            },
            ["2026.7.28.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "146d4a4eae272cc2be3e3004ddef93eef452cead780f0d379b9cecd0da7ef117",
                },
            },
            ["2026.7.27.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "78142bbeb84fe7e1b3abc4b8c96553ea619deb249b53596ad69301d66656a590",
                },
            },
            ["0.0.109"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "3cdd969235042d60e5afc18b124604a8739ded53ae8e6d655557faefa74f46ca",
                },
            },
            ["0.0.108"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "4eb5e42c72b36e306bfb3a690bcd02b28adb166f8922a672d8c8efdb977b203e",
                },
            },
            ["0.0.107"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "75aba4a5a01c568294c4a65dfa251bfa47418243c25dc57388d480c97087de36",
                },
            },
            ["0.0.106"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "fe52ff504a45f4487359af56d45220b7f6e2c769b077f1aa13642158a0ebdf57",
                },
            },
            ["0.0.105"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "d00ab1659e97c3f7258eb859f595cb8d904e6017086a4f1aa298c796406142cc",
                },
            },
            ["0.0.104"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "bc1bac6a9d2fb075f62e5c176e83769a3be4772401ed6ddff8bba8c0f6ac3d89",
                },
            },
            ["0.0.103"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "8043570bfebbc753c1dacf2fe36617aa0bc1eb1c674630192bfed176a5f7fb86",
                },
            },
            ["0.0.102"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "c15d891f8e0b885d059a919a172832c0d7e85adc04fb1ef592890d0103d31c8b",
                },
            },
            ["0.0.101"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "bff83b66d0c3a1318ca4d8d232d4d8223d1df91b94183e9d7ef1949d02bd7014",
                },
            },
            ["0.0.100"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "c327c3568288185f3551b040c1922082518e410c64d6831fd3d42d2cb8b51c28",
                },
            },
            ["0.0.99"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "265017a96eda114568781ce8a4ed6feaccebe2efe73c88d8a169b2817aea02e0",
                },
            },
            ["0.0.98"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "775e067236a472e982e14cd5d006292caf87bc95d60d0915d37d1f7d2e6298b5",
                },
            },
            ["0.0.97"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "45c52343bca1e7ffea232e5023cf0e8cfd7377688d3bd4ef71eb58d46de3fa71",
                },
            },
            ["0.0.96"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "821ecf4e2db18c5bd152a8fe1c3e9c2e8ac6ef72ffa239a538637acb87ad2382",
                },
            },
            ["0.0.95"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "b7a656c22d6a14fd5da6232fc062f9d642911cffda4557b52ba9008ed713aa2f",
                },
            },
            ["0.0.94"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "e42de624f8c0a94d68f3278529792d5690fae3180fccdb478128fb5e3872bdc3",
                },
            },
            ["0.0.93"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "5e6483878587fc22c76d4dec52a076a4d5420858b0569333d8ea40b8f4723081",
                },
            },
            ["0.0.92"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "b41014f67514c4aedf2e5f170b01412a1565067e46cd8306b8fd89ff1ac7a7ec",
                },
            },
            ["0.0.91"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "6823685a12df1b6f74c6932fc0028a64a8fa08ac5081ef1795c24be0570e0d98",
                },
            },
            ["0.0.90"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "3aff54e0bd16975c1adc101962d5feb6f158679c6c8704e9531a57a9aa6770e9",
                },
            },
            ["0.0.89"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "575058be33246d051734698b517b211787ccb6029598b70eaa0d502d3d4306d5",
                },
            },
            ["0.0.88"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "9c5e52beb1f866ab3edc40a24a12c8ff620540764d6eb1432f62097039c59a06",
                },
            },
            ["0.0.87"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "5fa21e75b3212614877c50d9aa3f230b6c5b68fe8fab46e1e46eb48729985929",
                },
            },
            ["0.0.86"] = "XLINGS_RES",
            ["0.0.85"] = "XLINGS_RES",
            ["0.0.84"] = "XLINGS_RES",
            ["0.0.83"] = "XLINGS_RES",
            ["0.0.82"] = "XLINGS_RES",
            ["0.0.81"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "19ce6993fa82043a9e79448635547f6127624568893fdd8e12e71b9e7d78bb43",
                },
            },
            ["0.0.80"] = "XLINGS_RES",
            ["0.0.79"] = "XLINGS_RES",
            ["0.0.78"] = "XLINGS_RES",
            ["0.0.77"] = "XLINGS_RES",
            ["0.0.76"] = "XLINGS_RES",
            ["0.0.75"] = "XLINGS_RES",
            ["0.0.74"] = "XLINGS_RES",
            ["0.0.73"] = "XLINGS_RES",
            ["0.0.72"] = "XLINGS_RES",
            ["0.0.70"] = "XLINGS_RES",
            ["0.0.68"] = "XLINGS_RES",
            ["0.0.67"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "60941ad9e1ff0b9fcc93c291d7accbb07f1b008285fc4f9d7c8e5375015e810f",
                },
            },
            ["0.0.66"] = "XLINGS_RES",
            ["0.0.65"] = "XLINGS_RES",
            ["0.0.64"] = "XLINGS_RES",
            ["0.0.63"] = "XLINGS_RES",
            ["0.0.62"] = "XLINGS_RES",
            ["0.0.61"] = "XLINGS_RES",
            ["0.0.60"] = "XLINGS_RES",
            ["0.0.59"] = "XLINGS_RES",
            ["0.0.58"] = "XLINGS_RES",
            ["0.0.57"] = "XLINGS_RES",
            ["0.0.56"] = "XLINGS_RES",
            ["0.0.55"] = "XLINGS_RES",
            ["0.0.54"] = "XLINGS_RES",
            ["0.0.53"] = "XLINGS_RES",
            ["0.0.52"] = "XLINGS_RES",
            ["0.0.51"] = "XLINGS_RES",
            ["0.0.50"] = "XLINGS_RES",
            ["0.0.49"] = "XLINGS_RES",
            ["0.0.48"] = "XLINGS_RES",
            ["0.0.46"] = "XLINGS_RES",
            ["0.0.45"] = "XLINGS_RES",
            ["0.0.44"] = "XLINGS_RES",
            ["0.0.43"] = "XLINGS_RES",
            ["0.0.42"] = "XLINGS_RES",
            ["0.0.41"] = "XLINGS_RES",
            ["0.0.38"] = "XLINGS_RES",
            ["0.0.37"] = "XLINGS_RES",
            ["0.0.36"] = "XLINGS_RES",
            ["0.0.35"] = "XLINGS_RES",
            ["0.0.34"] = "XLINGS_RES",
            ["0.0.33"] = "XLINGS_RES",
            ["0.0.31"] = "XLINGS_RES",
            ["0.0.30"] = "XLINGS_RES",
            ["0.0.29"] = "XLINGS_RES",
            ["0.0.28"] = "XLINGS_RES",
            ["0.0.27"] = "XLINGS_RES",
            ["0.0.26"] = "XLINGS_RES",
            ["0.0.25"] = "XLINGS_RES",
            ["0.0.24"] = "XLINGS_RES",
            ["0.0.22"] = "XLINGS_RES",
            ["0.0.21"] = "XLINGS_RES",
            ["0.0.20"] = "XLINGS_RES",
            ["0.0.19"] = "XLINGS_RES",
            ["0.0.17"] = "XLINGS_RES",
            ["2026.10.24.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.24.1/mcpp-2026.10.24.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.24.1/mcpp-2026.10.24.1-windows-x86_64.zip",
                    },
                    sha256 = "ac4f0402fdd49db8b62677f240bb9888031a7f35f4790ce96061da5b0887a8e6",
                },
            },
            ["2026.10.26.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.26.1/mcpp-2026.10.26.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.26.1/mcpp-2026.10.26.1-windows-x86_64.zip",
                    },
                    sha256 = "cb23ddd765570cd94db31407ab56951f175c67fe38b5f40e62522f518b42e989",
                },
            },
            ["2026.10.26.2"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.26.2/mcpp-2026.10.26.2-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.26.2/mcpp-2026.10.26.2-windows-x86_64.zip",
                    },
                    sha256 = "862ddd69338352e79efc7f850bef2e0b551816ef17a63eede148529ad7a14c45",
                },
            },
            ["2026.10.27.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.27.1/mcpp-2026.10.27.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.27.1/mcpp-2026.10.27.1-windows-x86_64.zip",
                    },
                    sha256 = "c3885675425d331d5405274acfb19f83b38fbf2f99be4971d1d29f068f0d8197",
                },
            },
            ["2026.10.28.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.28.1/mcpp-2026.10.28.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.28.1/mcpp-2026.10.28.1-windows-x86_64.zip",
                    },
                    sha256 = "16f8ff9a1cbbf91396ab20a217def39edcafe7041ea40b2fa8408c7bec3c39d5",
                },
            },
            ["2026.10.29.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.29.1/mcpp-2026.10.29.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.29.1/mcpp-2026.10.29.1-windows-x86_64.zip",
                    },
                    sha256 = "4a5f49734d9de2091962595c522708a22e7155d3a943e26ef320b5321df92ee8",
                },
            },
            ["2026.10.30.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.30.1/mcpp-2026.10.30.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.30.1/mcpp-2026.10.30.1-windows-x86_64.zip",
                    },
                    sha256 = "830dc40ddf476d1b87ea39959efd6fb67cce289582d9bd6f081ad8f6158ef981",
                },
            },
            ["2026.10.31.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.31.1/mcpp-2026.10.31.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.31.1/mcpp-2026.10.31.1-windows-x86_64.zip",
                    },
                    sha256 = "8b1a46558300f76c03f714746dedfed48e8a4ee6832ccaa275d348d0e78a80ae",
                },
            },
            ["2026.10.31.2"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.31.2/mcpp-2026.10.31.2-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.31.2/mcpp-2026.10.31.2-windows-x86_64.zip",
                    },
                    sha256 = "026210e1dcbb4b403749a35fe08b95b66334173b771f434c7f3a8e829a0e692f",
                },
            },
            ["2026.10.31.3"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.10.31.3/mcpp-2026.10.31.3-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.10.31.3/mcpp-2026.10.31.3-windows-x86_64.zip",
                    },
                    sha256 = "34136d00173f6ed25192e5bf7325376e4719a7dcdd4e620cc002b7495144834d",
                },
            },
            ["2026.11.2.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.2.1/mcpp-2026.11.2.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.2.1/mcpp-2026.11.2.1-windows-x86_64.zip",
                    },
                    sha256 = "ee016b1dc37164c2f9e76caa863ab6bbc72d51e8909f6ef43cf7ae71004a4cf6",
                },
            },
            ["2026.11.2.2"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.2.2/mcpp-2026.11.2.2-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.2.2/mcpp-2026.11.2.2-windows-x86_64.zip",
                    },
                    sha256 = "473b1b3ebc9651ca1f3cda9b1864ea8e5be33ce7142c7626b90511b6521c0b7e",
                },
            },
            ["2026.11.3.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.3.1/mcpp-2026.11.3.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.3.1/mcpp-2026.11.3.1-windows-x86_64.zip",
                    },
                    sha256 = "e38678187fb42e9572104d384163625f7953f104f1d972c54a915b3652b1e81e",
                },
            },
            ["2026.11.5.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.5.1/mcpp-2026.11.5.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.5.1/mcpp-2026.11.5.1-windows-x86_64.zip",
                    },
                    sha256 = "9102270d4a3efd178d0cee560d582307c3b9a642137d5d4a6b78b559b3f717d6",
                },
            },
            ["2026.11.7.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.7.1/mcpp-2026.11.7.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.7.1/mcpp-2026.11.7.1-windows-x86_64.zip",
                    },
                    sha256 = "2141974b831df3f0421d07974b675ab9037e05834e93ebad8a22ebdd4566512a",
                },
            },
            ["2026.11.7.2"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.7.2/mcpp-2026.11.7.2-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.7.2/mcpp-2026.11.7.2-windows-x86_64.zip",
                    },
                    sha256 = "13e85683ab5870435234e2763cf806842a2e2083e3a0032c6193031322065d30",
                },
            },
            ["2026.11.8.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.8.1/mcpp-2026.11.8.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.8.1/mcpp-2026.11.8.1-windows-x86_64.zip",
                    },
                    sha256 = "ba01285023d7d72cc66ffd1164c9fd08b761a5809ead2bfa6bcd5fb4336b6e72",
                },
            },
            ["2026.11.9.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.9.1/mcpp-2026.11.9.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.9.1/mcpp-2026.11.9.1-windows-x86_64.zip",
                    },
                    sha256 = "99c902d5df2ff728a0a8b707a0db5b137fd884dbb2a4f6a151aa20386530b95b",
                },
            },
            ["2026.11.10.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.10.1/mcpp-2026.11.10.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.10.1/mcpp-2026.11.10.1-windows-x86_64.zip",
                    },
                    sha256 = "d0e0cc0bdc1b1a9882a493b730c364cd130283ab3d89042dce0ded06eaba0d19",
                },
            },
            ["2026.11.10.2"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.10.2/mcpp-2026.11.10.2-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.10.2/mcpp-2026.11.10.2-windows-x86_64.zip",
                    },
                    sha256 = "e158b07d38f73e26701b48a2cbf1b7eb50749447903672ddb3544b220747128c",
                },
            },
            ["2026.11.12.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.12.1/mcpp-2026.11.12.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.12.1/mcpp-2026.11.12.1-windows-x86_64.zip",
                    },
                    sha256 = "1ceae78a8867dfe0896cb5ef84b8ebc2ee9dabfb369c31cfc31547e92dc14b00",
                },
            },
            ["2026.11.13.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.13.1/mcpp-2026.11.13.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.13.1/mcpp-2026.11.13.1-windows-x86_64.zip",
                    },
                    sha256 = "35f5085725b79914a62a9766ca042da7bb3e53034e592614865e8ed3caa48ae2",
                },
            },
            ["2026.11.14.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.14.1/mcpp-2026.11.14.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.14.1/mcpp-2026.11.14.1-windows-x86_64.zip",
                    },
                    sha256 = "1f61ccdaf0eae39cf69d965d48af3d9c6ae1e83e3aff6c900e1859e7adaf3b7e",
                },
            },
            ["2026.11.15.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.15.1/mcpp-2026.11.15.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.15.1/mcpp-2026.11.15.1-windows-x86_64.zip",
                    },
                    sha256 = "1b0a52b959e2cdf5422d53c334f8e0e3d6ff7c09851543ffe1d7de7cc7cffde2",
                },
            },
            ["2026.11.16.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.16.1/mcpp-2026.11.16.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.16.1/mcpp-2026.11.16.1-windows-x86_64.zip",
                    },
                    sha256 = "89fd8ff1a5398e9e4f4bce1ec41c1f8872850af5ee197ec4f14796dd59f3f2a2",
                },
            },
            ["2026.11.17.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.17.1/mcpp-2026.11.17.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.17.1/mcpp-2026.11.17.1-windows-x86_64.zip",
                    },
                    sha256 = "57fa66d58ef314c64a1f298eb61d15d98c48d5f459185c9e384f2c8a5ca84d0c",
                },
            },
            ["2026.11.17.2"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.17.2/mcpp-2026.11.17.2-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.17.2/mcpp-2026.11.17.2-windows-x86_64.zip",
                    },
                    sha256 = "f0b527f8ba232ae80e53a1abfe2d8c0a96ff3827d69b294d0229954ad27c4573",
                },
            },
            ["2026.11.18.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.18.1/mcpp-2026.11.18.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.18.1/mcpp-2026.11.18.1-windows-x86_64.zip",
                    },
                    sha256 = "0800f2a7f3979c35f7c5a8f24c3470c8fdc8d53cdcd93b3faf0c9800b4502e42",
                },
            },
            ["2026.11.19.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.19.1/mcpp-2026.11.19.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.19.1/mcpp-2026.11.19.1-windows-x86_64.zip",
                    },
                    sha256 = "1fe0948ace88f2c4c3867c8e93d368ddd621831e76427393bc0f897260ebbf03",
                },
            },
            ["2026.11.20.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.20.1/mcpp-2026.11.20.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.20.1/mcpp-2026.11.20.1-windows-x86_64.zip",
                    },
                    sha256 = "b0e71cbaf8943ea06a0c10417efd7f724ab6c888edf0e0ec5fa6ee07717ba8aa",
                },
            },
            ["2026.11.21.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.21.1/mcpp-2026.11.21.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.21.1/mcpp-2026.11.21.1-windows-x86_64.zip",
                    },
                    sha256 = "a39c91c15f082458210e76874ed6ee88b3402c357ac723fb2faa12c2b82bcff4",
                },
            },
            ["2026.11.22.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.22.1/mcpp-2026.11.22.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.22.1/mcpp-2026.11.22.1-windows-x86_64.zip",
                    },
                    sha256 = "16754db3d70554b4fc34fabe138ee599869c47a58465c68471dfa2d4fcca811a",
                },
            },
            ["2026.11.23.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.23.1/mcpp-2026.11.23.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.23.1/mcpp-2026.11.23.1-windows-x86_64.zip",
                    },
                    sha256 = "a533aaad2c734b9a003746f83b092ed4a2ec681edc71a7ed84ae30521f598a03",
                },
            },
            ["2026.11.24.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.24.1/mcpp-2026.11.24.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.24.1/mcpp-2026.11.24.1-windows-x86_64.zip",
                    },
                    sha256 = "d8daa68cb4aca10ab5468711b6ea159e2c2761d766c18d8daed82eaeecae1bac",
                },
            },
            ["2026.11.26.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.26.1/mcpp-2026.11.26.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.26.1/mcpp-2026.11.26.1-windows-x86_64.zip",
                    },
                    sha256 = "4a12f5d299a5b9cd75eed8f5c39f9ffad4548a446a1016832a1318bd484e55d6",
                },
            },
            ["2026.11.27.1"] = {
                -- 1: config() declares the completion protocol (no profile block).
                revision = 1,
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.11.27.1/mcpp-2026.11.27.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.11.27.1/mcpp-2026.11.27.1-windows-x86_64.zip",
                    },
                    sha256 = "0db0038c069fe25cc60b6bbe06af133ec6c4c2783f993f28e70713dfb6a17ced",
                },
            },
            ["2026.12.4.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.4.1/mcpp-2026.12.4.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.4.1/mcpp-2026.12.4.1-windows-x86_64.zip",
                    },
                    sha256 = "86ed522714dcd6e95d9fe66aabd0afdff3b52570220eb298de4e0da8bcfce881",
                },
            },
            ["2026.12.6.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.6.1/mcpp-2026.12.6.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.6.1/mcpp-2026.12.6.1-windows-x86_64.zip",
                    },
                    sha256 = "ea05d817928886a2e5bffba3b1fdf9f789ce29803fcc5aed1bcc9767677652bb",
                },
            },
            ["2026.12.6.2"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.6.2/mcpp-2026.12.6.2-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.6.2/mcpp-2026.12.6.2-windows-x86_64.zip",
                    },
                    sha256 = "655f968a12885e8e6254c01f34a23798bffe60a4601ff797908c0b29247b6ee7",
                },
            },
            ["2026.12.7.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.7.1/mcpp-2026.12.7.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.7.1/mcpp-2026.12.7.1-windows-x86_64.zip",
                    },
                    sha256 = "22e53c94c0809eafcefae82736456bd2cb0726c70287f4d8993e84bfc5c3d998",
                },
            },
            ["2026.12.7.2"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.7.2/mcpp-2026.12.7.2-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.7.2/mcpp-2026.12.7.2-windows-x86_64.zip",
                    },
                    sha256 = "e772036bae3238e39d479c5e70ba985509d8a162a27f33ac413d3691355926d0",
                },
            },
            ["2026.12.9.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.9.1/mcpp-2026.12.9.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.9.1/mcpp-2026.12.9.1-windows-x86_64.zip",
                    },
                    sha256 = "fb856fb373b92274101e77cd8f46fe2cf9eae455ffd8a36537901520bd89b6ae",
                },
            },
            ["2026.12.12.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.12.1/mcpp-2026.12.12.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.12.1/mcpp-2026.12.12.1-windows-x86_64.zip",
                    },
                    sha256 = "672e7ad97c7c77d751b0d618c44536b67b09e3370d94ceb954f5735c33d26ff7",
                },
            },
            ["2026.12.13.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.13.1/mcpp-2026.12.13.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.13.1/mcpp-2026.12.13.1-windows-x86_64.zip",
                    },
                    sha256 = "24b352b6f4e4605cd3b62084ca5892e2c4c9cbd306cf2c96a7bc2911a1b4f6ff",
                },
            },
            ["2026.12.13.2"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.13.2/mcpp-2026.12.13.2-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.13.2/mcpp-2026.12.13.2-windows-x86_64.zip",
                    },
                    sha256 = "8ad719ebb3c3fd3c0b825bdc4d63f0c9989c0e4ef92e026522dc14138da3fdff",
                },
            },
            ["2026.12.18.1"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.18.1/mcpp-2026.12.18.1-windows-x86_64.zip",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.18.1/mcpp-2026.12.18.1-windows-x86_64.zip",
                    },
                    sha256 = "c57a9299b6be56d07d1d4a871bceb45fa5fd6a178a0d592af8d43fba94d3725d",
                },
            },
            ["2026.12.20.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.20.1/mcpp-2026.12.20.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.20.1/mcpp-2026.12.20.1.okb",
                    },
                    sha256 = "1271e5db78cc13a22f4dd3c945d88e4b8b6eeb3faaf1f6e6c1bb9281bb8591f5",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.20.1/mcpp-2026.12.20.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.20.1/mcpp-2026.12.20.1.okb",
                    },
                    sha256 = "1271e5db78cc13a22f4dd3c945d88e4b8b6eeb3faaf1f6e6c1bb9281bb8591f5",
                },
            },
            ["2026.12.20.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.20.2/mcpp-2026.12.20.2.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.20.2/mcpp-2026.12.20.2.okb",
                    },
                    sha256 = "67fd7e5710d2bb3407fee631dcebd42344089fa2fc8792805a13adf07c5fb036",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.20.2/mcpp-2026.12.20.2.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.20.2/mcpp-2026.12.20.2.okb",
                    },
                    sha256 = "67fd7e5710d2bb3407fee631dcebd42344089fa2fc8792805a13adf07c5fb036",
                },
            },
            ["2026.12.22.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.22.1/mcpp-2026.12.22.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.22.1/mcpp-2026.12.22.1.okb",
                    },
                    sha256 = "64fc0b500fc6b1e100a65e33dce06c8cbcb835b8a9a7d4e9bceb3f93fa491524",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.22.1/mcpp-2026.12.22.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.22.1/mcpp-2026.12.22.1.okb",
                    },
                    sha256 = "64fc0b500fc6b1e100a65e33dce06c8cbcb835b8a9a7d4e9bceb3f93fa491524",
                },
            },
            ["2026.12.22.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.22.2/mcpp-2026.12.22.2.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.22.2/mcpp-2026.12.22.2.okb",
                    },
                    sha256 = "e2877c7d7229c548e69df7aab0dd0c91fbe8eab7a119a1eb796f7aab3aed9c5e",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.22.2/mcpp-2026.12.22.2.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.22.2/mcpp-2026.12.22.2.okb",
                    },
                    sha256 = "e2877c7d7229c548e69df7aab0dd0c91fbe8eab7a119a1eb796f7aab3aed9c5e",
                },
            },
            ["2026.12.22.3"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.22.3/mcpp-2026.12.22.3.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.22.3/mcpp-2026.12.22.3.okb",
                    },
                    sha256 = "533bb8c1462543c8d1d012dc07916bfae7e15feeb82efb1a27e3b7e34e45d00e",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.22.3/mcpp-2026.12.22.3.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.22.3/mcpp-2026.12.22.3.okb",
                    },
                    sha256 = "533bb8c1462543c8d1d012dc07916bfae7e15feeb82efb1a27e3b7e34e45d00e",
                },
            },
            ["2026.12.24.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.24.1/mcpp-2026.12.24.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.24.1/mcpp-2026.12.24.1.okb",
                    },
                    sha256 = "9ec0b4bd93bf78f9630286dd1bbb390b4b23be238e7c198633ac84d1ca325db0",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.24.1/mcpp-2026.12.24.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.24.1/mcpp-2026.12.24.1.okb",
                    },
                    sha256 = "9ec0b4bd93bf78f9630286dd1bbb390b4b23be238e7c198633ac84d1ca325db0",
                },
            },
            ["2026.12.26.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.26.1/mcpp-2026.12.26.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.26.1/mcpp-2026.12.26.1.okb",
                    },
                    sha256 = "4d7ecda251b0823ca6d476b2787a107a4cf2ff15d6f35f80c238968289f04779",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.26.1/mcpp-2026.12.26.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.26.1/mcpp-2026.12.26.1.okb",
                    },
                    sha256 = "4d7ecda251b0823ca6d476b2787a107a4cf2ff15d6f35f80c238968289f04779",
                },
            },
            ["2026.12.27.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.27.1/mcpp-2026.12.27.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.27.1/mcpp-2026.12.27.1.okb",
                    },
                    sha256 = "6286df2758b3947db9f64f3fe893558d098708480eb05ec00135a11f78c9cfdb",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.27.1/mcpp-2026.12.27.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.27.1/mcpp-2026.12.27.1.okb",
                    },
                    sha256 = "6286df2758b3947db9f64f3fe893558d098708480eb05ec00135a11f78c9cfdb",
                },
            },
            ["2026.12.27.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.27.2/mcpp-2026.12.27.2.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.27.2/mcpp-2026.12.27.2.okb",
                    },
                    sha256 = "256f31e9c70a006d3b70c9b5669708d4e0d55b8c7a0665bb235579c38f36596b",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.27.2/mcpp-2026.12.27.2.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.27.2/mcpp-2026.12.27.2.okb",
                    },
                    sha256 = "256f31e9c70a006d3b70c9b5669708d4e0d55b8c7a0665bb235579c38f36596b",
                },
            },
            ["2026.12.27.3"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.27.3/mcpp-2026.12.27.3.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.27.3/mcpp-2026.12.27.3.okb",
                    },
                    sha256 = "ff3218ab0123631c9476a16f1d74e445f814a8cc7036fa17786cc82e52401552",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.27.3/mcpp-2026.12.27.3.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.27.3/mcpp-2026.12.27.3.okb",
                    },
                    sha256 = "ff3218ab0123631c9476a16f1d74e445f814a8cc7036fa17786cc82e52401552",
                },
            },
            ["2026.12.29.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.29.1/mcpp-2026.12.29.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.29.1/mcpp-2026.12.29.1.okb",
                    },
                    sha256 = "e19b5250d7c2e5de20f8d4a1e1cdde79219c3fbc0f18c91213007cd05d83b859",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.29.1/mcpp-2026.12.29.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.29.1/mcpp-2026.12.29.1.okb",
                    },
                    sha256 = "e19b5250d7c2e5de20f8d4a1e1cdde79219c3fbc0f18c91213007cd05d83b859",
                },
            },
            ["2026.12.29.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.29.2/mcpp-2026.12.29.2.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.29.2/mcpp-2026.12.29.2.okb",
                    },
                    sha256 = "521518dc553768c64fe6fd51af854c925c865aff899334905721a3340f707561",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.29.2/mcpp-2026.12.29.2.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.29.2/mcpp-2026.12.29.2.okb",
                    },
                    sha256 = "521518dc553768c64fe6fd51af854c925c865aff899334905721a3340f707561",
                },
            },
            ["2026.12.31.1"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.31.1/mcpp-2026.12.31.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.31.1/mcpp-2026.12.31.1.okb",
                    },
                    sha256 = "0c6109fe3f7c34b4b2bc57c4def75c86a2a6aabed91edf34faa2a49e379e659d",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.31.1/mcpp-2026.12.31.1.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.31.1/mcpp-2026.12.31.1.okb",
                    },
                    sha256 = "0c6109fe3f7c34b4b2bc57c4def75c86a2a6aabed91edf34faa2a49e379e659d",
                },
            },
            ["2026.12.31.2"] = {
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.31.2/mcpp-2026.12.31.2.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.31.2/mcpp-2026.12.31.2.okb",
                    },
                    sha256 = "6a82f815148e0cad34046ca7633da6703ae191f34a3b3216d2314d1943d352b9",
                },
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/xlings-res/mcpp/releases/download/2026.12.31.2/mcpp-2026.12.31.2.okb",
                        CN = "https://gitcode.com/xlings-res/mcpp/releases/download/2026.12.31.2/mcpp-2026.12.31.2.okb",
                    },
                    sha256 = "6a82f815148e0cad34046ca7633da6703ae191f34a3b3216d2314d1943d352b9",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.log")
import("xim.libxpkg.system")

local function mcpp_bin()
    local exe = "mcpp"
    if os.host() == "windows" then
        exe = "mcpp.exe"
    end
    return path.join(pkginfo.install_dir(), "bin", exe)
end

local function ensure_runtime_dir()
    if os.isfile(mcpp_bin()) then
        return true
    end

    local archive = pkginfo.install_file()
    local mcpp_dir = archive
        :replace(".tar.gz", "")
        :replace(".zip", "")
    local runtime_dir = path.join(path.directory(archive), path.filename(mcpp_dir))
    if os.isdir(runtime_dir) then
        mcpp_dir = runtime_dir
    end
    os.tryrm(pkginfo.install_dir())
    os.mv(mcpp_dir, pkginfo.install_dir())
    return os.isfile(mcpp_bin())
end

-- ─────────────────────────────────────────────────────────────────────
-- Shell tab completion. mcpp 2026.11.27.1 and later answer their own
-- completion (`mcpp __complete <words>`, mcpplibs.cmdline's protocol), so the
-- recipe declares the protocol and xlings writes the four adapters, places
-- them in the SubOS and loads them from its profile; they follow `xlings use`
-- and go with the version (xlings design 2026-11-27 §22.3 item 8). An older
-- mcpp has no such entry and declares none.
-- ─────────────────────────────────────────────────────────────────────

local function answers_completion(version)
    local want = { 2026, 11, 27, 1 }
    local i = 0
    for part in tostring(version):gmatch("%d+") do
        i = i + 1
        local n, w = tonumber(part), want[i] or 0
        if n ~= w then return n > w end
    end
    return i >= #want
end

-- ─────────────────────────────────────────────────────────────────────
-- From 2026.12.19.1 a release is one okb: mcpp's ok images for every
-- architecture, which the client starts with its entry's okrun (xvm
-- `format = "ok"`; mcpp design 2026-12-18 §5.6). The payload root keeps it as
-- `mcpp.okb`. The index's client floor, xlings 2026.12.19.1, is the first
-- client that starts an ok program other than xlings itself (2026.12.18.1
-- gave it xlings' own start words) and whose interface meets mcpp's
-- requirement table; an older client reads an older snapshot.
-- ─────────────────────────────────────────────────────────────────────

local OKB = "mcpp.okb"

local function is_okb(file)
    return file ~= nil and tostring(file):sub(-4) == ".okb"
end

function install()
    if is_okb(pkginfo.install_file()) then
        os.cp(pkginfo.install_file(), path.join(pkginfo.install_dir(), OKB), { force = true })
        return true
    end
    return ensure_runtime_dir()
end

function config()
    local completion = answers_completion(pkginfo.version()) and { protocol = "cmdline" } or nil
    if os.isfile(path.join(pkginfo.install_dir(), OKB)) then
        xvm.add("mcpp", { file = OKB, format = "ok", completion = completion })
        return true
    end
    ensure_runtime_dir()
    xvm.add("mcpp", { bindir = path.join(pkginfo.install_dir(), "bin"), completion = completion })
    return true
end

function uninstall()
    xvm.remove("mcpp")
    return true
end
