package = {
    spec = "1",

    name = "luban",
    description = "luban: programs and agents, each in an environment that says what it finds, what it may reach and what becomes of its changes; systems and machines made from the same",

    homepage = "https://github.com/luban-os/luban",
    repo = "https://github.com/luban-os/luban",
    licenses = {"Apache-2.0"},

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"tools", "luban", "subos"},
    keywords = {"luban", "luban-os", "subos", "environment", "machine", "image"},

    -- TWO PROGRAMS OF ONE NAME, one after the other. From 2026.12.28.1 it is luban-os/luban's own release: ok images,
    -- the same bytes on every system, and beside them what starts them. A payload is the directory
    -- luban-<version>-<os>-<arch>/, and `luban` alone is registered, so that it is on the PATH every shell of the
    -- home has -- cmd, Git Bash, a PowerShell that runs no profile.
    --   bin/okrun         the loader of images
    --   bin/luban         a link to it (Windows: luban.exe, a copy), with its launch record luban.okrun
    --   lib/<arch>/*.oke  luban, luban-init, luban-service, luban-agent
    --   bin/openhal-*     the providers of processors, windows, graphics cards and sound, of this system
    --   lib/<arch>/machine/  macOS and Windows: what the Linux of a person's systems begins with
    -- A machine's kernel is a package of its own, xim:linux-kernel-virt, which who makes one is told of.
    --
    -- Up to 2026.12.5.2 it is the command that was released with xlings (openxlings/xlings, apps/luban), one static
    -- program that drives the xlings of the home it runs in. Its systems are worked in by the newer one, but for the
    -- first one it made in a home, which comes over by `luban export` and `luban import` (luban-os/luban, CHANGELOG).
    programs = {"luban"},
    xvm_enable = true,

    -- How it is checked (xlings design 2026-10-21 §6.1): luban status --check runs
    -- `run` and `launcher`; a desktop session (luban-os-ci L3) the rest.
    extensions = { luban = { checks = {
        { id = "luban-runs", what = "luban answers", run = "luban --version", timeout = 20 },
    } } },

    xpm = {
        linux = {
            ["latest"] = { ref = "2027.1.1.1" },
            ["2027.1.1.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "801cf6e76b1d4218c62ef67d413a14a29a9bfdba908070d4d62f5369d14b0455",
                    x86_64 = "ef09938dc08104f4badc6bf911bad60b92f1dd237b66168b91b1ed358e72133e",
                },
            },
            ["2026.12.31.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6cbb65500936a0b8ec63d0f3d3f788f94d1bb4abaeb7d6e6d5746f2db97a8c1f",
                    x86_64 = "7a0ca26a0679f5d09376969ba0f04cf6c7383bc1734f3208813fc3dc0c52921a",
                },
            },
            ["2026.12.30.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "aa66dc0bf209c8597948af5f7f76bfffe630fbdc86cf4d2e4f340cf5b0e63302",
                    x86_64 = "8074434193cec14d1cedbe7be067cd254d60ebbd9585814679bafdae8d902a02",
                },
            },
            ["2026.12.29.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "fad1413d2c42a7cc62562e239e62d46d3acf989b86e0c4d4a3c2cfc81dab4a96",
                    x86_64 = "989e45c57b5c36fc0b2843b6ca5d987d4ef647ab04cd211c7b1a9339117ca5a0",
                },
            },
            ["2026.12.28.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "41468b38c50f36461ba3d9456407cab62549c36385f1f0055d5e0f9b45a76552",
                    x86_64 = "68f0117c912ab762f75dada311432727c29c587528861fb6082b27c5c58fe561",
                },
            },
            ["2026.12.5.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8f6923386d402e414adcbc13bf770fb7fafa129f2fcc612b6e09ca3cfb84674f",
                    x86_64 = "db3270553b141b437401fc665168549fa06dcada5994d679548cff5fbe6657c1",
                },
            },
            ["2026.12.5.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "0777b826e374b818b63248ec76659d9011e3be2ddb20f73b749e81742f0d9400",
                    x86_64 = "5c82c6f1bbb5ac16abb030267e623b90dd448a6137253d0dc10a0c950c32df03",
                },
            },
            ["2026.11.23.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "7b31c43202906a35853b5c23e18dbed9f01683447e7e581b81f6178edf0d7063",
                    x86_64 = "330163402d58cb97afdaf90d9496da326e9098af607908b5350a622ec61da810",
                },
            },
            ["2026.11.22.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "986e7bcd44dc565b7078a84c900aa6b90e0658dc3b17a8709b0f546bbdda9f8c",
                    x86_64 = "ee5bca53ef75083d30e821ef53d89a69ed845ad0429110011531598509cd2fa0",
                },
            },
            ["2026.11.21.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e138bc92a2d40e73b6e29d66754e54db3f0f492baca2db8e89792c093a836ece",
                    x86_64 = "866c48bf1460aceb7652346f377ce0339b2893936135aff0187af3d86069c552",
                },
            },
            ["2026.11.16.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "9c453213e57b433bc671f5df21593c2cec2f8d3e968cfa82d4db441bba07410c",
                    x86_64 = "d07d47bced5345b438eaca2089e965c06ce9f1b1b86b538a050fc36b151bc4a3",
                },
            },
            ["2026.10.26.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8283f4c91485fe478b782cff84f169aff3c831a0a4fb56507deb54f7cc7e3605",
                    x86_64 = "23966e1593ebb87ac3939a43f4e151fdda6f55af76189be1c9e01bd30daf23eb",
                },
            },
            ["2026.10.24.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "4b81e922c2073b97faf007622372f58d9a4524592d74de9099bb2dfac07b2cf7",
                    x86_64 = "f96c34b11e487338c5b263d4102c1682d0f71c9ae8353706829683b30d41b73b",
                },
            },
            ["2026.10.24.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "f4d504f65ca170c2e47932d7027a2ea899069a7f3fcf1bedcc8a557b13dd9a93",
                    x86_64 = "4ccc44c7314c1994bb964f51140f5709eba158e950602ed695712dcb82333ef0",
                },
            },
            ["2026.10.24.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "3fac2aeb4913bc5d3b3166260ba9f1d753ebb721c2d685d170da75441d52da9d",
                    x86_64 = "f7756b4e7f1944b3992c6956bbcfb5824c50126bf8ac5b88fcab57b21ef12aad",
                },
            },
            ["2026.10.23.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6c4c563dc418a65639ac382d5ef6914d0785a6c04ada4bdd44796bd1449a41d2",
                    x86_64 = "308464c84bf4bacc62018a85c7df7fddf3a9c9294d2cbdadb76e765c18a4776e",
                },
            },
            ["2026.10.23.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "414a809d5b976aebffed3af4f6777266c63e6ee1a3ec04cf07c589b643294e4c",
                    x86_64 = "805f5652d4de27aedab364cbbd8c5c4bd9f0236285566a2d6b85df3c71bc4d85",
                },
            },
            ["2026.10.22.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "5947b0fdf4f6e6ce561ba6610c8f754455f18826726328ad273e03644d299b1d",
                    x86_64 = "1ad9c9965f1d0a5ae3b37ac7352d626e6122a083c91b14376b4e833dbd9f967a",
                },
            },
            ["2026.10.22.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "dc2f73a0d575a1a7eaac106a62fb959bb1c66db9e3e15cd5e8d205ecdc76ad86",
                    x86_64 = "580432ee843d161d9b8923b33d8baee4651b057a83cb4118bfd4ef84df0632ad",
                },
            },
            ["2026.10.22.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "305bd46bbe897d4be57ac26cedd04452e0cdf91250ae8e4f3dd9070867d216aa",
                    x86_64 = "31cd638ec1b500bd215590c1f9d14e019da50e82315ca0572ab0f8d944d5b24e",
                },
            },
            ["2026.10.22.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "3435c90c57c6c02d1520e48e1c466542d5a5b0443445e7478de36af948826767",
                    x86_64 = "588f23d122d916a7ba5d1805ceaceca9c69e71021ab3fd27108b955941cf8a0d",
                },
            },
            ["2026.10.21.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "645b63e001ab8e31d362e36b27a59d8685e28c0051abc4104640c2222465f41c",
                    x86_64 = "5050f3228557f58592ab8cbdaa25a245b3b5d0436db7fc4f7b3b30ca08735fc4",
                },
            },
            ["2026.10.21.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "53c51262edd95bd83fe864af3be6e5e753b0cf3a80a7f9a4dd3ae445893ca18e",
                    x86_64 = "97ae225c175585eb9b6608dbfb06787934f653faeac81373d921ebeb2421865b",
                },
            },
            ["2026.10.21.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "04013d4ad756f1aeb1b45f7e1965e22560b660a69fdfa01724e40f7e838a2a10",
                    x86_64 = "67346315977d7923652dcaac2ac343746a14063b95c38d1b9ce967e0392999ac",
                },
            },
            ["2026.10.21.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "9fc0decd2273e552fc54d9a0a0d8da6a1fbfc27dede6e6a15daa10e56fcc19a8",
                    x86_64 = "99bf191a33cc06ebeb2274b8ac7eb7ec1706240258a6f7f70a84dbbf07a1cbb9",
                },
            },
            ["2026.10.20.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "b05ff07e7d28cfdf8ddc275e192da999e486220fdad80ca41e6fe5f72443548e",
                    x86_64 = "77861cd009c4dca8de16db74913d1b943e2b973c3970ab593181d00f69233c33",
                },
            },
            ["2026.10.20.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "0fb36262cf887041453a76b09b550aa5c8d929bd5fc11bd268dac0d0e9d4b2a6",
                    x86_64 = "dc866e09ef8e18ec0fab524571e2ec192fca2f8dd00909265c058a5075775b26",
                },
            },
            ["2026.10.20.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6628e5056293ec3855e2492f07f21183e50c641dac4e93b9400010e993427486",
                    x86_64 = "f111d3b88a3b1f0d262c1bd2cbf2833ecbca6c78f616be02ec507a9a297a506c",
                },
            },
            ["2026.10.19.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "f672331ac2c6b3a500c78b0b1aab486737d8b1709714c766ac328184b2c3b482",
                    x86_64 = "a7c15784678113ccfade135b768e4b728f2eb8d0d0fe2878fdacc2932de797d1",
                },
            },
            ["2026.10.19.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "137ef2643afa17392a31a5695037fa876591fb9d2cace00af296c2fad3c9f972",
                    x86_64 = "ec21c97dea76c9413436a4646f494159e1ac3dc4326706e22aec5db1d1530631",
                },
            },
            ["2026.10.18.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "b245390e53a62b2065942c9dce5b9e321c622b29b5219b07fe6f897d703bc44d",
                    x86_64 = "a1f37741d526fc4495af1b6cbd65839480a7e3bfb9c18beb50ba215c17f86f33",
                },
            },
            ["2026.10.17.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "29e19651971ea43d7cb7c26a144e20773c2597b83794ca08b3f776806b815541",
                    x86_64 = "dc4131fcf651c3c669376b100671f1aaf0e611afd49703bf7af6f5c399cf3e6e",
                },
            },
        },
        macosx = {
            ["latest"] = { ref = "2027.1.1.1" },
            ["2027.1.1.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "0fd8c44c22b5a10e8721b0957b47d6b9c167fb7bb7f37f9b60e8026697fcd837",
                },
            },
            ["2026.12.31.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a3e884f544538fa26e176f22c3894466a26cd84ee02868dccfbb99074513e54a",
                },
            },
            ["2026.12.30.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "9cf3d69ea74f3f1368231efde46f3d5ceb4707a97e26aa2e5e262846c8a91ae9",
                },
            },
            ["2026.12.29.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "d753b72cc136fd994dcf944985a5cb75337734fbec819d74e05f84f684cc32f1",
                },
            },
            ["2026.12.28.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "b89ff6acb38bef47a867d415bf091e0771e9b2e27c8178f4ddce99d4f363b533",
                },
            },
            ["2026.12.5.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "29058dbd0ccaf78253407e51d62af289ffc747669f1a6b33fa16d06b3ab13b5d",
                },
            },
            ["2026.12.5.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "77e66b6fc0cd6be62c72b56ba3386b7ebb06748b49ab35983e10fc5ea2293af7",
                },
            },
            ["2026.11.23.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "dcd1d5290c7bc5abae3cccf7057ae16ea8d1d2bbdd3c5c18f1a5d33cd58840ef",
                },
            },
            ["2026.11.22.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a42d509dde749208aaadbc4464c728a021fa058732c7bcbb29bb980df80f9a35",
                },
            },
            ["2026.11.21.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "4178aa61c6bd4658c2b203d862cc3e6719d3d3a5139ebfad2cb59db18ccbf4eb",
                },
            },
            ["2026.11.16.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c6df9fec402dea7dfb1508267f67ab656698c36e337b094fb275752b81c20205",
                },
            },
            ["2026.10.26.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "93811ae889368e52f9ade68771e07f61f069443a289bb234c7b5dbd5cfb0478a",
                },
            },
            ["2026.10.24.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e1d02ee79d1b6d2670d045d2e0cb123a717f4930cabbdd861479419400bf438a",
                },
            },
            ["2026.10.24.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "3705f6aa8843ea00dbd258fc12394ffcc364dbcc9a6610ae69a0605ec9423a08",
                },
            },
            ["2026.10.24.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c6e7cc418e79dcd24d5a54a0b076a0e396257bb2e45444866c6b3c80c8b0be18",
                },
            },
            ["2026.10.23.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "1608055be69ea301dece2117df8be1ba2367e8d6e18082cd178a9de460449075",
                },
            },
            ["2026.10.23.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a30491781560f9cd4e2e525f63a0e37839a3afa66d1779f83cde98683a9f2821",
                },
            },
            ["2026.10.22.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "f3839a63213077592a419edd2c501fd2fc2bd1f96547f93d6993c60ffbf8cee9",
                },
            },
            ["2026.10.22.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "ebcb8db3add367fbd02a834166cd3bd4b510fecd0054aaacc748f0602a982164",
                },
            },
            ["2026.10.22.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "f47aae89ce1efaa2b17cbb16cff480cfb819f9b178cad012fb6ce74352ea0719",
                },
            },
            ["2026.10.22.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "73949b4f71a0968abd009913641f59f14b9c49ee0c96ec9a08ae0fff790329b9",
                },
            },
            ["2026.10.21.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "7446a84c1e247451c69616749c38632b7f81a8e1273598119f70b48d42a51457",
                },
            },
            ["2026.10.21.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6c8ae12cc98d4b21f75cef0db0ec282dc32e17d5e44fdbc2f3ae5d1f6468667c",
                },
            },
            ["2026.10.21.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "d8f832362ab6c42101de315ecb553e67c04159ebda297fe43a4460ff8d8ccae8",
                },
            },
            ["2026.10.21.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "eac3f104304993fe743d5b6d5565f367e7d026bea770cef5e222e975373be8a7",
                },
            },
            ["2026.10.20.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "65ddac3a705b1fe639f65df57a54208f5d114b71a17831834df4fb2e6d04c7f2",
                },
            },
            ["2026.10.20.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "275fb98984be58d50d6db7489dc17688fba7c09815f90764e442769c4f83c529",
                },
            },
            ["2026.10.20.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "32ba024b8eca903fb4d9b7565d55c4c29645308e04b996f44bb8a9a8eee089f3",
                },
            },
            ["2026.10.19.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "56a84c4ffb9b2aec0ef4ece8fd23bfda9b464472c0df2256fd13a12e76235408",
                },
            },
            ["2026.10.19.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "59ba1ef830abc1ad9536746264f5ca42aba1034a4de2748b3cb79c9957a91094",
                },
            },
            ["2026.10.18.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "36d85b92a649ff9886113204a7fb6c57e77803372269593f31ffe43a3c87af44",
                },
            },
            ["2026.10.17.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "06edd18c3646192199691b2ebb19d69d712b481e3c22830463e646fc5467dc45",
                },
            },
        },
        windows = {
            ["latest"] = { ref = "2027.1.1.1" },
            ["2027.1.1.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "a43fbf5076d2ed72de1da03d11c4b330828b4b29f9f30375d9fac6363b45c18a",
                },
            },
            ["2026.12.31.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "1cd37961435a7eb8b64f0d56a89a3cd4f48b2a9cee57d4e297bacc577e3a6edc",
                },
            },
            ["2026.12.30.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "c7cfd46dedefceaab5a9878ca8b37a4d49744fb2078cae8655ef82b8e0471994",
                },
            },
            ["2026.12.29.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "a1dfa908fe75855db5e7c8694db33a949beb3298880941b1a3add2a47d5a45ab",
                },
            },
            ["2026.12.28.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "4eb44aaed8f8b3349670ae346c264f3f72459a3ed067081645bd1f99f47de4df",
                },
            },
            ["2026.12.5.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "50822415efe9ac791bc1da90928486186d5237fa9252c421c61d57e341e48bd9",
                },
            },
            ["2026.12.5.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "cd650b05a15e0b348375368f213f2f07d9ce86fcd88519b51740f4e9a34d7b0d",
                },
            },
            ["2026.11.23.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "a01cadd02cae635495b89d4a013845803623512e2e9e35d821227c3f53aa2998",
                },
            },
            ["2026.11.22.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "111a1d1b9cd9a4d0f2b4efe14d159af045fe3839c979f5e1ce2482a514c77dc6",
                },
            },
            ["2026.11.21.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "c5b39fd8767728343e1c24cc40c5b1dfa6efc6b800e45d2110b203178f6448c8",
                },
            },
            ["2026.11.16.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "dac04e1f31f8eb11eff1ff1312d171673b5e8d1c8e17b1a2076d9c141e42eedb",
                },
            },
            ["2026.10.26.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "8a7a6bb8612dda0e12f0687336a4a3e8861b1bca6d070b9986f9e69c730115d5",
                },
            },
            ["2026.10.24.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "c31003d8592e5358149c181fbc4028002e2bd09650afbed3a44d45a99340a41f",
                },
            },
            ["2026.10.24.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "62b4c435bdabe054977cb9301a5e52ef80263e69c368bfb610a475d241fcc6f6",
                },
            },
            ["2026.10.24.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "c98026d1c25030962282fd90475a8b1d1894013da2f5fc54a4f6bcba73108a4e",
                },
            },
            ["2026.10.23.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "fc8ade5fb6e6eb570d30081eb4ab6391d207b2663aee9aa2bfde0233a2ea9ea5",
                },
            },
            ["2026.10.23.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "73541abd906bc16cea0d97f713dafeb33241312a1e86af821919420413653ed8",
                },
            },
            ["2026.10.22.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "490d30d17fdd7ae71838f21e41c7342f6466e291fbf01ea4dae46c9f0b2a5d8e",
                },
            },
            ["2026.10.22.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "dcf4a2d151170b4b930787abc1c9aea3278591c67ef8f8e7fe2e97020244646b",
                },
            },
            ["2026.10.22.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "e51cd7cc932cb2c74410f30320ae93cc656d9882a4ad9967ceccbe2690c02a04",
                },
            },
            ["2026.10.22.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "e3c66e1b675cd37f2e311f60be4ef8ca293497ba6465b05b24308b85d3a6588f",
                },
            },
            ["2026.10.21.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "b40cdcc1d747797d0b835c68879eadf9ac68efe6065939449401941fc20ca007",
                },
            },
            ["2026.10.21.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "92dedb45f3f395447fe85c19c0a2951f9a62b446e2e7069e4fb22c86a5f980ae",
                },
            },
            ["2026.10.21.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "1cd5ae2b9056b8217712f8493048ccaae55874fcebab901cc2d9bd167db4aa6b",
                },
            },
            ["2026.10.21.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "3a21652a6e4051463ce311413b9b1567e02d148292623801d67238a1958d0858",
                },
            },
            ["2026.10.20.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "04a97b88eb9d8cc3faee1b819744c47089430364b9fcc785031b0b1489349e72",
                },
            },
            ["2026.10.20.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "0d426406f2f6f63a403ea638e4d0c9278a5463ccb04a943803bfe1b2078e6deb",
                },
            },
            ["2026.10.20.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "8179f840e1403c6faed36de64c3d0db7b0a43eb5793bcfe8af5232ac65c7ab74",
                },
            },
            ["2026.10.19.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "2d8ef923d1b576d6dafd3c5126a9a128cf02219183e992f4346254b9d246c9a6",
                },
            },
            ["2026.10.19.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "af1784366a7b7e38a35c7b6e835cf04186a5cbdd2da8171cfa1e70045b818d51",
                },
            },
            ["2026.10.18.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "e8f2c60ac46bbd732c313649bfd1a66ced415d77bbacc49dac2fe6125db29d76",
                },
            },
            ["2026.10.17.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "867cc559549b06daa1a5fd0b360d1fbedfefde62db0b39d6d07576c3a501639c",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")

-- bin/luban (bin/luban.exe on Windows): the payload extracts into
-- luban-<version>-<os>-<arch>/, a .tar.gz on Linux and macOS, a .zip on Windows.
local function exe()
    return is_host("windows") and "luban.exe" or "luban"
end

function install()
    local dir = pkginfo.install_dir()
    local payload = pkginfo.install_file():replace(".tar.gz", ""):replace(".zip", "")
    if os.isdir(payload) then
        os.tryrm(dir)
        os.mv(payload, dir)
    end
    return os.isfile(path.join(dir, "bin", exe()))
end

function config()
    local at = { bindir = path.join(pkginfo.install_dir(), "bin") }
    -- luban.exe is a copy of the loader, which finds luban.okrun beside it by the name it is started under. Up to
    -- xlings 2026.12.29.1 a start by its record gives it the shim's path for that name; by its file it is its own.
    if is_host("windows") then at.alias = "luban.exe" end
    xvm.add("luban", at)
    return true
end

function uninstall()
    xvm.remove("luban")
    return true
end
