package = {
    spec = "1",

    -- base info
    name = "xlings",
    description = [[Xlings | Highly abstract [ package manager ] - "Multi-version management + Everything can be a package"]],
    type = "package",

    authors = {"Sunrisepeak"},
    maintainers = {"d2learn"},
    contributors = "https://github.com/openxlings/xlings/graphs/contributors",
    licenses = {"Apache-2.0"},
    repo = "https://github.com/openxlings/xlings",
    ci = {  },

    -- xim pkg info
    archs = {"x86_64", "aarch64"},
    status = "stable", -- dev, stable, deprecated
    categories = {"tools", "package-manager", "version-manager"},
    keywords = {"xlings", "package-manager", "version-manager", "dev-tools"},

    -- Only `xlings` is registered via xvm.add in config() below.
    -- The other CLI entry points the xlings binary recognizes — `xim`,
    -- `xinstall`, `xsubos`, `xself` — are multicall aliases that
    -- `xlings self init` (xself::ensure_subos_shims) wires up on xlings's
    -- own install side, NOT here. Listing them under `programs` would
    -- make CI's declared-program audit demand a shim from this xpkg's
    -- config(), which it never produces, so they don't belong here.
    programs = { "xlings" },

    xvm_enable = true,

    hook_access = {"user"},
    -- Recent mirrored releases use XLINGS_RES so downloads can
    -- resolve through the configured multi-mirror resource service.
    -- Historical 0.4.x entries keep their direct GitHub release URLs.
    xpm = {
        linux = {
            -- Written by xlings' release (openxlings/xlings tools/bump_index.py):
            -- each version an XLINGS_RES entry with its sha256, and latest.
            ["latest"] = { ref = "2027.1.1.2" },
            ["2027.1.1.2"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "e11cfaa50f6fb137e01491668a35957e992bf4d8e8b96b3e347c90db0525c906",
                    x86_64 = "e11cfaa50f6fb137e01491668a35957e992bf4d8e8b96b3e347c90db0525c906",
                },
            },
            ["2027.1.1.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "d688623eb311ceca051bdc76ce278ad6522aecdb092aac634aee56eb904a1f79",
                    x86_64 = "d688623eb311ceca051bdc76ce278ad6522aecdb092aac634aee56eb904a1f79",
                },
            },
            ["2026.12.31.2"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "c251a76dd010df5c4a10f9b0469d27b06ba75eb1865855e8ec31fa1f1a8790f2",
                    x86_64 = "c251a76dd010df5c4a10f9b0469d27b06ba75eb1865855e8ec31fa1f1a8790f2",
                },
            },
            ["2026.12.31.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "79c3e0b3460eddda9c63d367baa641caeeb9b89b1573eab892ef780665edb18a",
                    x86_64 = "79c3e0b3460eddda9c63d367baa641caeeb9b89b1573eab892ef780665edb18a",
                },
            },
            ["2026.12.30.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "fd648ea90ab232cb7bc4d8bda8ea33a64114dd6e4897ede5d97185804e491f52",
                    x86_64 = "fd648ea90ab232cb7bc4d8bda8ea33a64114dd6e4897ede5d97185804e491f52",
                },
            },
            ["2026.12.29.2"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "a46a7c25e20e711da69851fd466860d127d0c3679ffaa55a9ebe85665ed15422",
                    x86_64 = "a46a7c25e20e711da69851fd466860d127d0c3679ffaa55a9ebe85665ed15422",
                },
            },
            ["2026.12.29.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "d519d3b74c560e4e39c86c010fd49bddb48c9a87838c37e8e05f1c9b81fe80a9",
                    x86_64 = "d519d3b74c560e4e39c86c010fd49bddb48c9a87838c37e8e05f1c9b81fe80a9",
                },
            },
            ["2026.12.28.2"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "b6d81ffd30fc8e30250401245c507c20fc65a3c54572c1398d6e191f48b5a462",
                    x86_64 = "b6d81ffd30fc8e30250401245c507c20fc65a3c54572c1398d6e191f48b5a462",
                },
            },
            ["2026.12.28.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "7ae582786034840cbc3a277dffaaf0ec8850ea75d8f20a1a377708fb7c26353a",
                    x86_64 = "7ae582786034840cbc3a277dffaaf0ec8850ea75d8f20a1a377708fb7c26353a",
                },
            },
            ["2026.12.27.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "9981bb1696e9598843ae1e8fb2faa9ded26047ccdaf4ae280c56fb371e21dd33",
                    x86_64 = "9981bb1696e9598843ae1e8fb2faa9ded26047ccdaf4ae280c56fb371e21dd33",
                },
            },
            ["2026.12.26.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "c802da944400758502394e6db8aa6c174575624446a30a73ab0d302394e083a6",
                    x86_64 = "c802da944400758502394e6db8aa6c174575624446a30a73ab0d302394e083a6",
                },
            },
            ["2026.12.25.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "49b697b678775809fb2a1c5dd9051147f7c9afb859c7dc291a47d336e497c343",
                    x86_64 = "49b697b678775809fb2a1c5dd9051147f7c9afb859c7dc291a47d336e497c343",
                },
            },
            ["2026.12.23.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "33ab4124a38f3b6f6bb1cc06373602d6310ef464a99fd18488d2de8ae22749d4",
                    x86_64 = "33ab4124a38f3b6f6bb1cc06373602d6310ef464a99fd18488d2de8ae22749d4",
                },
            },
            ["2026.12.22.2"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "91b92038b8e40d93f500acaff9d586274b172bc8eb38136d757b3607ff7a2e4c",
                    x86_64 = "91b92038b8e40d93f500acaff9d586274b172bc8eb38136d757b3607ff7a2e4c",
                },
            },
            ["2026.12.22.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "c731470b3292e202c8e9a2a30c1c6280b7ec086d9048dc8f18e8dab5861fa5e4",
                    x86_64 = "c731470b3292e202c8e9a2a30c1c6280b7ec086d9048dc8f18e8dab5861fa5e4",
                },
            },
            ["2026.12.21.3"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "2921405d431c4fbbb5b86796ea044af56d25405ce93d2de9daeeebd84b710fb7",
                    x86_64 = "2921405d431c4fbbb5b86796ea044af56d25405ce93d2de9daeeebd84b710fb7",
                },
            },
            ["2026.12.21.2"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "c9ecb8c9027c84d187f9e82ed0e65f45962acf22babbb7be62061fbf444dfc4b",
                    x86_64 = "c9ecb8c9027c84d187f9e82ed0e65f45962acf22babbb7be62061fbf444dfc4b",
                },
            },
            ["2026.12.21.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "ee185079abba0bf9cc7dac4be630d5013d584ff764270e1a64c7e4a2b9fbd567",
                    x86_64 = "ee185079abba0bf9cc7dac4be630d5013d584ff764270e1a64c7e4a2b9fbd567",
                },
            },
            ["2026.12.20.3"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "1c0f44fae1fcae909e5888352e3baa4acfe98d4b7fbcbd6ed65ae1fe1df65d84",
                    x86_64 = "1c0f44fae1fcae909e5888352e3baa4acfe98d4b7fbcbd6ed65ae1fe1df65d84",
                },
            },
            ["2026.12.20.2"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "e836f99b3e6fa297d3dfda0a70350990be36db32cad192b140168838174a6ea0",
                    x86_64 = "e836f99b3e6fa297d3dfda0a70350990be36db32cad192b140168838174a6ea0",
                },
            },
            ["2026.12.20.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "d85e95b9bb71d8b1bc0bc7a7707722adf60f0a08b763b2bda90f5e424b9afa6c",
                    x86_64 = "d85e95b9bb71d8b1bc0bc7a7707722adf60f0a08b763b2bda90f5e424b9afa6c",
                },
            },
            ["2026.12.19.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "77b3a550845959733d54ca5ace52866eb783f25acc4ad24137a0412f6a891a9b",
                    x86_64 = "77b3a550845959733d54ca5ace52866eb783f25acc4ad24137a0412f6a891a9b",
                },
            },
            ["2026.12.18.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "cb865c7421380119d96e8e66e8aac4aa8e289db9bd68e233a30acb62f062760e",
                    x86_64 = "cb865c7421380119d96e8e66e8aac4aa8e289db9bd68e233a30acb62f062760e",
                },
            },
            ["2026.12.17.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "524bef3dc8531ea2850f0051f51fb51bce1f027767f3f4d43a2a6d4e9d4b611c",
                    x86_64 = "524bef3dc8531ea2850f0051f51fb51bce1f027767f3f4d43a2a6d4e9d4b611c",
                },
            },
            ["2026.12.5.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "47d5b8025b172312f83ac44f5496e30547fc3e62c0d67f96bc7d84f82a46152f",
                    x86_64 = "1532775c31307d912f4fb548164cdfdb8fa222ff2060b4b84fd72e4d3b2fbf85",
                },
            },
            ["2026.12.5.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8cfb0d5ff4b7d183ecbc8dd52f233af260f0eadd850f4b2b91c437f94f6d93d9",
                    x86_64 = "c7ea703d3ad65e770e6c60bb85244b73adaa5adb35f331372042e8dfa5b258ab",
                },
            },
            ["2026.12.5.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "1a68d6e0e75800833b1ad67c1dce877064dd8521be5fdbaa1455b03f53d11b71",
                    x86_64 = "4963677a9059b22383fad489416f578412e0b47286bdcf1110dc64c698d784c9",
                },
            },
            ["2026.11.23.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "d45caa93b86ebf50ea31bb5c38e0457ad5a3376dadd63dc608e8e96b7183d40a",
                    x86_64 = "a0b348ab235e6a48012b133a72498461ad5ea08d09330cb3ee7663383e03b4e5",
                },
            },
            ["2026.11.22.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6b0c54cc1df7a8a8e90a05aeb41c5795419403372836523764266e58facfad9c",
                    x86_64 = "62e90a344e9986d7712790b038537c8ffd9efba98bd846c09b9492fb7ba420bc",
                },
            },
            ["2026.11.21.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "ef722d7a51f0947fcd61f92376edfa80818de90c2392b08301656025d449a032",
                    x86_64 = "8f259c0f1cc4ed8dae9424673f163fdcbc69d24430c672451eb2ab6d59a38b0b",
                },
            },
            ["2026.11.16.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "fc43864dc797e77c7b660b03c2e3aefbff442720e131a84e733a132bf4e19b0b",
                    x86_64 = "7978b3285b39c349caec386a7b2c35582883815217113415985e52df02aecb32",
                },
            },
            ["2026.10.26.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "b68822885f1c8c2452bd9c2f0ac9b5728a0cbd29f451f9c46cdc6dee4796b430",
                    x86_64 = "5c6e85a9c2b419e3ab8a35348b1a37abce93dafeba7b8d461970ec97d8c41a64",
                },
            },
            ["2026.10.24.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "4f40cdd1e80d14e67f82653e6f5f9d33238d25b9deac6daec7adc4ba257ab6c8",
                    x86_64 = "85ab42779aab761a7d8606e5f43573565c81b081b1e2a15cd650b3701f1c7529",
                },
            },
            ["2026.10.24.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "94b3bf78baf7c7ec20047cfe7ffe43a3dbd9b3e8a2c758a2ec85776bb58e4bfd",
                    x86_64 = "1fe0f736dc81468edb913dfe8cb4f4fdff1cd3a9e681f9d650d23c2b214e536c",
                },
            },
            ["2026.10.24.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e41e28f16aa725e84445a79811b27cda9e154179301df3ffdb59dab5e1a8c4fa",
                    x86_64 = "6d006ea93fc31a28470b4f83a036e046df44013b2c11ee7a4e9cd0d6e76e118e",
                },
            },
            ["2026.10.23.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "59185dd758c5afbc45311f25b125ff02dc3741ccc24c6f85246441878d879fd4",
                    x86_64 = "32aee85c3944802fcc990195807778a1bc24fedede9b37d716b65830b8ea37de",
                },
            },
            ["2026.10.23.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "2c7fb3618344fccb5996a49c7fd046ebe16a93876109e8812a0031ca59525922",
                    x86_64 = "30158fc3b04263c7484a3c87a3bb6364e37137de31aa402cae9392d63d651c67",
                },
            },
            ["2026.10.22.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "bbce31d7f3b2d91bbf5af8c068349d66866596ca55a4634badd3ff8fb9f8f02f",
                    x86_64 = "82aa1931e9f930d33329af5edb54fe60881e2f0daebbd2049f33a48beb6ce380",
                },
            },
            ["2026.10.22.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "d4594faad011133c4a3a9271fc7b1e06512b1ea90784d127057cb8024de39772",
                    x86_64 = "20e781cdfc4c1968bbe716003829c091b05bbcd2226687ef9fb094183a73b463",
                },
            },
            ["2026.10.22.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "244099d2c8b11e2676fcf90645e87956052497c3b1dc4c5ef633be64c66786b0",
                    x86_64 = "1d6ce715f41ab36c2506d204eaad054328e4446e8752760ab57d5d854c8a05a9",
                },
            },
            ["2026.10.22.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "0efe2c7812c4b0840896a690281649cfed6a4a764ff15b82fb7bec3f48b6c25a",
                    x86_64 = "8cac7fbeeff10a9f679080c31d415a7ea961e7fb7f63253d3092190e81a17557",
                },
            },
            ["2026.10.21.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "887d8740ec1f1e2d41116755748f9231d4cd768c5ed8bde6cc7c00b38193d40e",
                    x86_64 = "d35df3afc97df46cd6f88a2db7984eca97a45735aa4f75ab48d6604a241a8f9c",
                },
            },
            ["2026.10.21.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "394454aa93346193dd6033154d4754f1074e7a015d681e506fbe81cf7e3e7db6",
                    x86_64 = "871ac905b930b121d04879b642da7b4f38e81b36a97ccb6069c27d2f57e94d00",
                },
            },
            ["2026.10.21.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "ffe66ebf3d7ebb7750e20a6a7b3598fc0b608eef7ebdb900460fd2d4b28711e3",
                    x86_64 = "1560fbc7bb6666b2debfe29daf8607cebd308c1f8a4fb32a05ab7532f32ce2d3",
                },
            },
            ["2026.10.21.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e384556e7266f4806c10409ee644928f155d861f40478bf021e89fc557121e97",
                    x86_64 = "e1c594f07fbca678bb5883fc8f1c7beccceba75eee14ee7b131a32d3a1d65ad3",
                },
            },
            ["2026.10.20.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e8cf0b14d4a02c41efc8134c175fe5b394cfe2a419a091374ef4a7b362f816d8",
                    x86_64 = "83a6c3f5cf87f44107362fa53496086d7eae719d4989865cc6026e5b92d87fa1",
                },
            },
            ["2026.10.20.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "4ed934bb99952a77ee0d8f526311f83f6cb867948f4286580fa84fe2a64092f8",
                    x86_64 = "bb36a0bb909f8b11e94d7ef9671534bce33faa76f87f50d34a6963f31533dccb",
                },
            },
            ["2026.10.20.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "3dd4b465786eccade68fdf439946689f92d53a7bfb92a7308636f670a3a09633",
                    x86_64 = "2000a00a0c9772b5ff0c676270a6ad684a0b8df0289e9d774f185b197e4a8f09",
                },
            },
            ["2026.10.19.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "69efd85f8ff581f6dcb669f8a8d7b8968613ee3a71482459446063e953ec0ea7",
                    x86_64 = "0843c32eb1441ffaf3ab518b864e829cad6035e3d9c695f3c83ee0ae3ff13d74",
                },
            },
            ["2026.10.19.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e927a518b7b58fb212ac379f3b8583b1fcc789102ceb56cc82d1d23f08d09c6a",
                    x86_64 = "aa04c14827e8f4cf546bcbc232a03099259590071a7e6db3145b05ec71f7d4ba",
                },
            },
            ["2026.10.18.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "261777a4c8edbbd7b50857ced6c7183aa0dcca3fc378b636d9847872c6437a7e",
                    x86_64 = "1ac974cff47ca91ae2561ad65fc12cf9bf5737ff3d0be8f21650b757714f3c7f",
                },
            },
            ["2026.10.17.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8a9b25c6047c80f5a6dc351535e0f8001f1c18386b15088d53e476e1e4656ffe",
                    x86_64 = "d331f1c0bcbc5caeb76000e8e071259864c6f1a02be59beb3b8cd4c2fa26b7c3",
                },
            },
            ["2026.10.16.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "964c388852df1ed93de6ae8a564bd8f670a89e5768d48d842ebab50fe6d4adb1",
                    x86_64 = "d52dbd31b8a4dc7e8751436081a1d989880600b858d3280f1893b46fb7b17f1e",
                },
            },
            ["2026.10.16.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e19356b8b9ab0eebd7fc5df768e305018b3b95d571fdcee74876acda51e554c5",
                    x86_64 = "31c6350e6fff866dbcc36e6477429c4a2bdcdd54e6dcbb9a422cb48ad720ba5c",
                },
            },
            ["2026.10.15.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c000bdaf0542646f5ffbbb221623f822d301f06f3f65902d65bdc19636686da3",
                    x86_64 = "1e93a3ed0a3d511d48fb1b983119392f639438320c3cc53e924d0a1500dd7213",
                },
            },
            ["2026.10.15.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "899ea5558002a5628df9ef969541d07a6cfee8c3db51dbe3ef45b405eaf5f91b",
                    x86_64 = "48fd4cb33ef4ba9349aaee716c520101e0c613b2e9526eef3e9aab231a7a2f2e",
                },
            },
            ["2026.10.15.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "d7fbc5707c825dec5769f41188caea25f9a8b41d82349205a25966199f0bdb44",
                    x86_64 = "ff4c66fbe70ec8726c44b10153a631d9ce646131216d5bc155c2d3da433f0791",
                },
            },
            ["2026.10.15.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "2610fc5ecdff1179c27f9b00f1f8d682a600a8e63d621d273d5b3647a1306b70",
                    x86_64 = "31f881da8b88b50cd8bcf111f5aa354987a6f1eb7b191fec44520510d67b6ef7",
                },
            },
            ["2026.10.13.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "801dc4fbde6ec81ff0d47eb9d9fa411c8913291ccdb138a565a03d46e3b01c0d",
                    x86_64 = "26fcb3d98a9ae7de186e7f0635b56d396090882684bf65de6895c0c697eff099",
                },
            },
            ["2026.10.13.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "7c33d4aa0ccf7acd886337ec2a450df46d2e7afa0f84b8cc435f74e297935061",
                    x86_64 = "23999e06decba44515b3850824362af8c672d737fc2735aed056fb3e7b7b8940",
                },
            },
            ["2026.10.13.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "4d31bc0b565e455735e80f3995cff64bd92ba85318441270bd68c2f521ab8aa8",
                    x86_64 = "16b4754061e5164fa3a06cb8fd0113ae4a67a19b8ec07277dc6cab50d509c4cb",
                },
            },
            ["2026.10.13.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c63a1cb6eb0ef5a75d011b1c780fa689d0661f3acf0eb6ee6196f14068006cac",
                    x86_64 = "7f380d920b726f89460d8b7f76c9f9c167e82c1af7d351c0990ff394955ad6f7",
                },
            },
            ["2026.10.12.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "85b1f0c746d15b5176e5f6330b00ee678121e4c7cbff2005435c8952b39e0777",
                    x86_64 = "ac7c14868bce528e1ec3e42a20e310ac2f9b171648f2904e878c7596cafbb3d1",
                },
            },
            ["2026.10.12.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a8817f5993cc11314ac04300a57f241d5d2653f0e0155e2492e59e913ffe53f7",
                    x86_64 = "db00ca0f2bf8f1f1f6a1c0bf6c2e6e796243ba52e54b90f78b5a7b33c5b707ef",
                },
            },
            ["2026.10.12.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "7302c8a9031d73aaac53afe448e366425b18c8f896013a2b2ab9123d06ad149b",
                    x86_64 = "bcf9c50c2252a886509ce84cf8c8731773e3e35f16a7bf1c42d3e043005ce829",
                },
            },
            ["2026.10.11.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "0f80a7b83253a9d81af68c3b30b27d0ce85a11f095c21dad599248a9d5e70e66",
                    x86_64 = "feb2f3497e21f7b655037b8199121397fea732bab37af0ffc3bff21f332982cc",
                },
            },
            ["2026.10.11.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c359387b94a7f0606441904cfeac3ce500ef24338fef2cce29869242b770fdc2",
                    x86_64 = "f24f614b41d37c142338740372f69d767d3ca033bc4843eb88002ed5aa382e81",
                },
            },
            ["2026.10.10.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "4cc915db0ead8809a723e09f6c14a5d18c7177e8df3b1b12ea3971853ddc9a07",
                    x86_64 = "a78d86236ce044eb9969370f17e98e1cc0cfec68685f2aa946741fcfd12cc7a2",
                },
            },
            ["2026.10.10.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "f89e805ff2beebff2271feb0f92073fcaf370a71968b71e263c2c40421f06051",
                    x86_64 = "d79b6d0e67c3e33274e96d64c2d19382d75fc6984cdacf8763e3d67dc761bc6a",
                },
            },
            ["2026.10.9.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "45b3d1add5356ecb9576fff83424ab07ab7ece4778d5a0c54c298739c500d2e9",
                    x86_64 = "0f209a516db98b882bbf93128850bc6937cdf5d84ab15cefe37cdf9b74e56eb4",
                },
            },
            ["2026.10.9.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a594f7183bb2316f18472db3e304f1843e6a447b70b807169b4055d2b4f82e87",
                    x86_64 = "c9693fbd0fe6c345c8e6fe655668851ffb4f4ca23597e0b1b551ec3b1fa171ba",
                },
            },
            ["2026.10.8.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "50736b9ce28f2453de32e3db27f81efd4dd30889d267ea9d19e4ed57a3fbf13b",
                    x86_64 = "73084b1422aaf7e4afd449d0c113276764acb9026d36f28c70bfb873eccf9013",
                },
            },
            ["2026.10.4.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "692e89a8730d1de311b08ea7b9c544c330244de06532e9990b29bf7122566491",
                    x86_64 = "721f0e3752f5a43b023ed12d6327757ffb51b7814e302c1c88e3c3bf4b00a0b0",
                },
            },
            ["2026.9.30.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "92426ea73e98b8051b4f64fdf1a7b9f5f715b751fb0d14d84ad142375c4f53c5",
                    x86_64 = "5615a4dc04e7c50e8a6a3f88d3ff86a0eb405e8bc7151ccaef9db478e3c8e898",
                },
            },
            ["2026.9.29.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "7ad3ee3a2b0c1069cb99cee6285690ced4eded677093f712de1387deb1e6b4b1",
                    x86_64 = "2f1e8de1e80b392704ad7ab7f73b83340ba3f68ebefd374bc1480566432bc933",
                },
            },
            ["2026.9.28.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e04dfeb6766c0662969c3dc95f5da3e4dca57e11f3126248436231d26464faf3",
                    x86_64 = "672248ca8405b07e3767a4cfd785aba17eafd46f3f774561bf976b32bd61f159",
                },
            },
            ["2026.9.28.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "2b413dc682a806e901eec648d7afdbd47b27b846a25ca236d9a081c4bfbab9f7",
                    x86_64 = "7b847c03c20a6f05482102cefc3b36c831b2cacb71784b078b0443a55a72df21",
                },
            },
            ["2026.9.27.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "050f31f95ba3bbbc116a5f2aa0108397646a68c71edf3332294aaeb21fa4600c",
                    x86_64 = "b6cf2e8231ba9c8da1a606afd2ce615983e97de603b4ea408564df4007e693be",
                },
            },
            ["2026.9.26.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "ecc181682f290dc23e759290e67e8dff5db21e97739f72c45fd79c7ed7c7925c",
                    x86_64 = "e8d4055a34bbbd5b898d0886c9cebfd5fba9d6a270ede63e3d9c3ead32daf904",
                },
            },
            ["2026.9.26.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "dfae5cddbca1491a207400a2969184287f6ebdc6fb241dad0dce5d3eb6062a38",
                    x86_64 = "03b11b8a619dbd633c9bb98b0b53de904d0220db65c3d1ffaee04acc91338237",
                },
            },
            ["2026.9.26.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "047a63d73e0b735a809acf58fda16880d61738d2a31416443b623473cc82f52e",
                    x86_64 = "468cfe126678cbdc533c30018e8e43c1e6cd3b14df210834c5b8a3d19dfeed20",
                },
            },
            ["2026.9.20.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "5d03e42c0cb691177515b7864ae56702b98be8f61a79cca7a1066c9486a19263",
                    x86_64 = "e9fc49d0c3ccf83f0e9835856bac28610ec5871da12c85980a49d0d78793514a",
                },
            },
            ["2026.9.16.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8f01109b8421328801f18efe3e06ae08a32c9055ab9fefd422f160789b32d62e",
                    x86_64 = "9a7c01be4293ed10f836a7066ba958b0e519f2e6438e2665ace2c9e3746f53be",
                },
            },
            ["2026.9.14.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "2e627561b9e6bc499dafbb5d13861c21c48609973fb2fe75f9b97574704de3da",
                    x86_64 = "3e028260ea2ef376d6f48b97169dcfcd9cca3385be628ff40e2443abc3ddb137",
                },
            },
            ["2026.9.12.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "d2c83b8151c816acdf503d2f202cde8d741ad08bb7b7b5c77ee10bb58ba22bbc",
                    x86_64 = "924a1bdefce0f7cb6c96613c39f5d25fb9ae3b156c2ea68348fe6b38442d95e3",
                },
            },
            ["2026.9.5.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8c973b97960e29e5eb4e098e8cfdb004348016bdf76f137ac5f14b7a84b08bcd",
                    x86_64 = "f002160f9783e5fcae818273b98dd4a79be40ec4c1564082441779d0f9f59835",
                },
            },
            ["2026.9.4.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "13ecd56578681dd116eb03a5f922a75854a33095a7023cd5ae8708193f06ee15",
                    x86_64 = "644b7c27aad0f8d58ab1048233b252a4602f3bb6b1bcfc1d8a38bd4f9d8b55cb",
                },
            },
            ["2026.9.3.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c0a05986a0c91f2fd402897c1c3b11df3313be47a2026e39095f38c541260b65",
                    x86_64 = "367b13a157719302d52e6200d6848e71b0976ee748c46f5790a1d6bd89c39a75",
                },
            },
            ["2026.9.3.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e990a7681520f1f10e829387c1165167e212c67af5019fd8d486d4b9648efd6c",
                    x86_64 = "d3d7c1859a8df41a3919d481dd6ba3bd91f859ac86ab210fde335e62d4d91868",
                },
            },
            ["2026.9.2.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "ae9c59b70ac42d86b8d2fc1b19af781ee529c3f271eb6047f2aed7898f0f55f4",
                    x86_64 = "6d2041695895de3e7b6a405931f03c025eadb7f8f16a889fcdf633b9e07689d6",
                },
            },
            ["2026.8.30.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "24d5ba71072bb5be1171b8c2d9513ea718de0f665014a7ec588163514851fdd7",
                    x86_64 = "760dc6502d0921e0367bc7c825cd38f70b2d4a1cccfd8d6ed6a8f83cd95ad305",
                },
            },
            ["2026.8.30.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "372168c73be5f13fa120aaff1fff803db13e94d33923173729b29e1db7f437aa",
                    x86_64 = "69992e1c2f03d3afb81e967e71aa0d5debc66bf47a39bb5c86c63776176d4b8f",
                },
            },
            ["2026.8.27.5"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "88e090e359a0d8ed43a6bc4259dd76d94a81cb80312fadd1481a38e3223e25f1",
                    x86_64 = "1a6e18bd45a4d74b89dd9235037e63d673ce911bc8ee69180f2ed0a3fff05e59",
                },
            },
            ["2026.8.27.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "433b6a5ca616a0e20633202df1af346f0f8c63db1218c06577770ce714be9335",
                    x86_64 = "e2b40fff3696803c76bfd12f37263cea46469ac5c04d3b94203bdf7d84db9e28",
                },
            },
            ["2026.8.27.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "aa40aa2e21f82bf4ad7aaf5d237049655f3fa2283eb2465f8e1ae00ea77e2b55",
                    x86_64 = "077d31cbaafbdbc8742570b409c8d1530fc7bc60bb976a2d8ff1ef7bbe880679",
                },
            },
            ["2026.8.27.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "f077122ad35744de8b62ac55fb60395c2774cb0f63541c23780fd42e52bf7c75",
                    x86_64 = "24ee76f41414babf61d2b502e23da27891721786ae419f4f3bc2060d6a1a9436",
                },
            },
            ["2026.8.27.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "da17d78513b5d24f3aa92122e7b24a4e67d1652c3d168fb5d163d7883447b55f",
                    x86_64 = "9582d5b4d017874668bc90c4a9087afd925b86a836c0578bca023b4a0085334b",
                },
            },
            ["2026.8.26.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e3617279ba6186b6a0791a03d594849a5e575274bdb4bb703e9aff378a54f834",
                    x86_64 = "36e3f9ab657b0c58b3270644c22057944dcb68ab4ac267ba0dbc2b4b74be877f",
                },
            },
            ["2026.8.22.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8298820bc87c0744aca6962eeaf40c3db168d65d3089513f8475613a054e58ad",
                    x86_64 = "389cee0e3d8c80deb0ec175bac347e04b071b8ef3d8318614e15e1b135679c62",
                },
            },
            ["2026.8.22.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "687ff846bafaf91a6661cd2a3c2d1fcc9ed2667060b6f8568ce50071ea812c99",
                    x86_64 = "c6c0b0c8c6fdd216be1fbf91773d0a56a2c2d1489a2fae7d57bdf5791313256e",
                },
            },
            ["2026.8.22.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "4e2b5a0b431801f9b19eafa4107fda3ac60aef4d32eea3a8a02c8bfa297550a6",
                    x86_64 = "2fd91390b0a778e9df215370a4a1d3e1b34eba8ce306f2f47b7810039d5c0d47",
                },
            },
            ["2026.8.22.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "1b86ba394170bec0e8a28d0b95d5103abb0f29e7d8128ba56fc5efe43408f7fc",
                    x86_64 = "017d6919ec34f45374a6d9fed5b86d34f09bc305acea4b56ea2e59a631b12fda",
                },
            },
            ["2026.8.17.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "82ba2b405b117d7c3d9b98d94011a6278a5198a64694f26a99cf78c424d29997",
                    x86_64 = "cf7c8e9674bdcb60a629e45a0ed6f3699f72cb31adb436e0f3e9cb18f2da4327",
                },
            },
            ["2026.8.17.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "fe3924a94e78d685c963485a6b689bd8842874c4d02d05f16b4b165fce7d52bc",
                    x86_64 = "d46f984198c2ee1dd7b4e21dc13a989ff40d3fc1892402838fbf78dea03b5251",
                },
            },
            ["2026.8.14.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "68f6f67e1c3423b977c8b13238fe8bdcd09434cb4aae4fc9a493c6fc44774e5a",
                    x86_64 = "7210ccf2c125f18ae22baea8777fec4facca5cd1acf9a8324652ccc1fac58065",
                },
            },
            ["2026.8.13.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "3deaf4318831238c06eaac7a6a96719f7c7fab63d5433bb6a5d6935b2cfa2a4c",
                    x86_64 = "214e416dc061a9f29d7eb6433b566d62e7c21a48573c8c76ac39b1f8f29b6301",
                },
            },
            ["2026.8.11.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "9d451e9322c7cc483778b76f0c8669f651ad04cf8ac54c9c9771acdbc7a3333e",
                    x86_64 = "997df12fbb7ff540cd1fe13633e9c85ac4972ab7b4891db7fa65131802fa3b0f",
                },
            },
            ["2026.8.11.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "0d889291a8bba381184513ed663a8bc834adba171d4349530a3838f4d9598811",
                    x86_64 = "46f224a9409674e70929d9adbc697921c27c038e4d27ed34535e9c472c2dc837",
                },
            },
            ["2026.8.10.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "938b215267740fc9048fc7e22ff574584904b55169a899de56212ea5f9a62a6a",
                    x86_64 = "ab568737bfb176bd15cc194bc06e594082c17d2781b3632c3971386038d6c3e0",
                },
            },
            ["2026.8.10.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "59327eceea46647eab1e092d05ba884c94818b7a5c6bda5a44c3baf3bfe4f7c6",
                    x86_64 = "4e9b7ef18b50cb2f7dfe52ba30c09e7c4edd61fe39291017a3233abcbb5e1e1f",
                },
            },
            ["2026.8.10.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "9fd51013d1b829638f066b61cac039ca9f0fbfe7cf4d95d426b1d23b594bd36f",
                    x86_64 = "48861edb9a6434e8db6187d7a9e23da7f600319ae545d302c4d0a5e0f41e04f3",
                },
            },
            ["2026.8.10.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "199856d1ad8c0eadfc9909b43486ecf579d0385d70f2ef27d2834005908c2569",
                    x86_64 = "336b92af2507d54457c3f7836cb93846727903d78a8f75c54142e3d8b57b87c1",
                },
            },
            ["2026.8.9.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "9ad785124273544cf1d0759e8586bd6ab62ea011336d17c8075ee40a83439e1c",
                    x86_64 = "ad0e05301dd9af53ae6fcfcd4887e0dc2cfd7685492a507650cca0860f9c16a9",
                },
            },
            ["2026.8.9.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6ac1c4e4ffd6d19d5c30ca6467d106fdf79350a2c2678707db2f7f328265ec41",
                    x86_64 = "ee132a54517ab25517a725e9925f1aa1e428099345b9005b413d36204c21a55d",
                },
            },
            ["2026.8.8.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6d044b54439fdcc28ffb61494c412163d3d9ce5c719809ac3b99b151ab6d1463",
                    x86_64 = "2725e9aae1a569370300e2edba8fbc1e7282d890cbfb8c89962a2e42423d2d0d",
                },
            },
            ["2026.8.8.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "d574995d4370e9f67d864fb873f7bbf2a13cd06d66d544244967e833736b6419",
                    x86_64 = "ea7d40e0e11c7fc049568c65cd281d3cf6d2cd54b33bcd30d1eafde10cccb774",
                },
            },
            ["2026.8.8.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "15a592d91a587900b23f6ae4b87afa797af205c98bbd6a5ded28073d39d9c621",
                    x86_64 = "7d0ece13dacb65e71413c1d395d5360f684991e83af03a9cd30cc07809e032b9",
                },
            },
            ["2026.8.7.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "7eea22ff0befd01c16425f949d214c91882ac42f0585146a1fdf93e6d16f6b04",
                    x86_64 = "701b5278b3f68dcd82e201e9a03a3e51c8b60240fa26f3a2569019857ae62656",
                },
            },
            ["2026.8.6.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "299bfb132382f18d5ff159d385832e599255345943644a6509b37d5ee4dfd8a1",
                    x86_64 = "3250a78c1081e2dec32b33ea9e2c553e2e931d1812219f16abffad03c9c26bb3",
                },
            },
            ["2026.8.6.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "b8dbb120d83084b23029af1e51f9425911e298f0da6ed93bdef6f4ddc6e167bc",
                    x86_64 = "6732dabbf49630ad8d26f1b6ca493d21265da616733e197237f1274cf03400f8",
                },
            },
            ["2026.8.5.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "5a4398cdc0a60b424abedd42821eaf070c929b8befe83238b7278b035ecc2ed4",
                    x86_64 = "fb58863685598f6f7de9ab014d402c7945fd19fddbccbfa0f911e49d505eff7f",
                },
            },
            ["2026.8.5.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a63cb586ddf7e8c92f67bd890136147e1e17cd58a21548ad6339eeba4e4e6654",
                    x86_64 = "a894befe69c773e9cffdce252623e6463c3e29a1824dd54a0f6102496fc822a8",
                },
            },
            ["2026.8.6.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "0ad56f89ea49aec340f9f6ed2c795ce88ed0688befddbb1246e45650a9c7cb82",
                    x86_64 = "3258978330f44fb0df9ad1274b3f766ae16ad18e1c308bf4b1919ddb2a4f883a",
                },
            },
            ["2026.8.5.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "f51dd49ca8d99233b56885f257b0e52f80f4785f6b65a16aefd2c09bfa77fb30",
                    x86_64 = "e7b73a94ed0f27528e870837270610aadf02d7b2fbb4b4da8a2a892757143cc2",
                },
            },
            ["2026.8.4.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "978dcc37ac6a13ecb0717e30dd6d1c176c2800f30240681268c5bd597b0c9284",
                    x86_64 = "902dab66bfb778be374969653163c5f09ab13c62b67076e87b81ef510aefe59a",
                },
            },
            ["2026.8.4.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "0aee364e54c0c8db5e3958e042277c0480eb63e73aceeb6e61d9c47768f3f777",
                    x86_64 = "f2a00bc45b177f0a4274f202126f367f117de44fc85067c58fe92e91d126e135",
                },
            },
            ["2026.8.3.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "b1f8b5526a44e71e5891516acb7462883b335cdfa2c5d899b36151ebcb8647bf",
                    x86_64 = "3d0a0f730f2056d18fcdfd2fb795814f5dc2322f0fffa1a487c49212a2f42f27",
                },
            },
            ["2026.8.2.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "7623e8a67e0de56ca8b0d83ce5addde1d3bfc2327d9ce862f60c4c0117513921",
                    x86_64 = "de71a4249c0d9075ce502b7e06791a8cffb88a1c98390f71c5721c5c14f7151f",
                },
            },
            ["2026.8.1.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "df50ed390b4fc9a1e079378552774a5faa7d55fd050d08d1dbdeaa5b0c418374",
                    x86_64 = "20e104a4a5ab59b3cec362af343a0fb9ec49bf5cfd69480bed7f3df135b54a77",
                },
            },
            ["2026.8.1.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "83e92f5606341abadb332435e89c96ae8831ace4cb2e8d7b712906e1aa3eacb4",
                    x86_64 = "d2878eb94468afe87368bc22e7b2bc3563f6f30fac440976288a51bd4d7797ed",
                },
            },
            ["2026.7.31.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "fabe6616d9953fd12527a4bf7e0efc38161a7e58857ee8d5a8e32b5ac17f0cd2",
                    x86_64 = "2fffcd0478bf99546b886521e37997bcdccad21c72cd76f03bfbc5bd0dc42cd5",
                },
            },
            ["2026.7.31.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "0646c71934b4b2845ccb0899ee91fe2a964e1e666ec5ac6746f41358ca51cd06",
                    x86_64 = "f3a62e6c9c4c50d068daff436cb8d597369a7158761bb2c73d3de77aa0946e2d",
                },
            },
            ["2026.7.31.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "56f13637deb57a232e33f14a789b56e2255313e24a596e8a5eeb2f2240d228e8",
                    x86_64 = "6f6c2e54f1344d81fe04626c1b40dc6243482bba2d3e578b425e9dfe6c5720ca",
                },
            },
            ["2026.7.30.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "169573a89d5a289ef822e219224fa385df24ef49ff46d740e8db34a93e7a3dd8",
                    x86_64 = "3454e793a3bbe0405fb9fd2f5b3906a138639554a6a592dd9f6d660b9f64a90c",
                },
            },
            ["2026.7.30.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "47a8d53498135d716af27f10eddc6ff77f381f52c33b199f3d8d645f735575c5",
                    x86_64 = "12ade330249c54a22bb053986573246c83ae30a9df5d11168ca3b78f8dc37f29",
                },
            },
            ["2026.7.29.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "3fe3c81292d9fda521416308cab713dae8abc4619006c2e8d708571947d55dae",
                    x86_64 = "4c2cc80c6c97e75ed01b0834bc4af020f1669732a2b2a2ae9a49e53d651b92b0",
                },
            },
            ["2026.7.29.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "744eabf07f720f8b027341775a88d112c3e20fc8e9d0a327c36a63446f2a688d",
                    x86_64 = "4040f6041cbbb7698713a5fde51f176127a568f14ec882d8f7c5f7772ab9c910",
                },
            },
            ["2026.7.29.0"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "67bdc7107f4a4ca1ca45839989f39dcdf8e2112504b7338ba7617be8ba8a2075",
                    x86_64 = "f3c09dd7ee66f0ca723516ab6c978d22a44b5284914b0d2b740a56888d537874",
                },
            },
            ["2026.7.28.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "f82ac14897eff6485c71e52c8d8ed389472a5e19b28baab890151a10ae1a921f",
                    x86_64 = "51473eaec87585d974583fc1157ee6411f44702677c28af2d6080160cd1abdd5",
                },
            },
            ["2026.7.28.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6b87aa0a81040ed6865d04fd4d6ed05799bc5c61d0ea38bbf5a20054c0b9eaa5",
                    x86_64 = "3c406cf5c8320861f04f7118576e7ac36b58065798d4537b0ac37df183d83fff",
                },
            },
            ["2026.7.28.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "10ebbdf8d111e9e0f1ad47fff86594f6c9a87c21786d4a28f8267baa9cfe150f",
                    x86_64 = "59c2433b88a6d0c3245353d1c24c41ebc99acc4a632ec06f2935169293957f8d",
                },
            },
            ["2026.7.28.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "29a175a831a31eb6bf177148f00e3b94fe7ef9b1fe3f157886df6f79f16dcddb",
                    x86_64 = "84152eb6c3874b8fd83c7efd13060fa3b95b7f92190f9245253ad1adfa7bf650",
                },
            },
            ["2026.7.27.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "da9fe2a4bdc7a68ae24de892367fac460b10f299d6e73ce03e104d77acd959b5",
                    x86_64 = "da6215abde3b7758fc2c5d09aa81e572d17a517a5a8f329b54a0295268e566c3",
                },
            },
            ["2026.7.27.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "5dd02944a0ceb409943f6ee6c49a1ee4141ed79b45fd4d8709ebce9f2eda1cfa",
                    x86_64 = "402a2f84249eaed3689bbd5e858b1eeb3b78c07c350ec1dd8024dd15fa2d4a1d",
                },
            },
            ["2026.7.27.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "86c30b69b5193ab448dd2dc3a0316802de1838d90662dba789d070c2300b7514",
                    x86_64 = "057ccca37d498d4bdd8f45a3dbb58cbc8fcc756a8ad7e9cf8c6516c2f86bb910",
                },
            },
            ["2026.7.27.0"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "0e3fa8ee53b69b552fee72c9f93f36af8327d01349145490eb12917b1c095bd6",
                    x86_64 = "0764db9b338633a25bb4bfd67681a8af0de7c3ef56a60a1967917d346502dce8",
                },
            },
            ["0.4.69"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "001da0cc4f736c64ce55433a62e88f680f17503e01149550dd81c283445f6760",
                    x86_64 = "ad9b5057120de35fe604ed6684f532a5ba10abac933aefc5ac924759872263b4",
                },
            },
            ["0.4.68"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "fed3ce2093d8245687eae6939a227addd5d334e28353f67cac3328a52abe830c",
                    x86_64 = "e1915d94c2e188f8dbe58adefeac8fc56f1a1354a4d1e3cfd7d9106d0885a7be",
                },
            },
            ["0.4.67"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "073cbae25b20fc98f258b7843825b18ec7a920239335406c6d858b3bdf3c2438",
                    x86_64 = "e0f50245ce5863c8a11be484e46605266995c350d599bcab14d66b7c4dc4ae3d",
                },
            },
            ["0.4.66"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "4389aaf62b2a0ae2923ca5c0294037a1f8cf0a76f63cef23bf78dc75ddcd9b56",
                    x86_64 = "42221038ac9786cae26f9165d62b1793b979542b47cb3c18408507517251cf35",
                },
            },
            ["0.4.65"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "beaf1ab5758029c37aa962883b71ed58e2d9aca638d8a067c699093dfbb17ff8",
                    x86_64 = "893b46dfa68d236079d5ec9383a12d4abdd7dc2f156197b2671f6c7eb7fde93d",
                },
            },
            ["0.4.64"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6a360997abb924f66bf4df8615ff9322e9125c12fc61b7be3d8e27e1f757ba72",
                    x86_64 = "68d030a16b56c6356d5f1dadee49f7a930c79925de4c49143b073ee066eb2f5a",
                },
            },
            ["0.4.63"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "596a6f57577293ca533a701136227ce353e0d4e0d7a623b77f84a9e2bc95fcea",
                    x86_64 = "3a435ae7ed58bd839053d9f5c72320a0123942ae9ccf920f424ce28f520076f6",
                },
            },
            ["0.4.62"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "fe8c4941bde3a9484a60abf668c7ac5232cd350965b6dfa702d42ce262263b66",
                    aarch64 = "93f32dbe3650173f3f9ead00aec274e126bba4acf7cac0e9ea1ec7d1e72f1bf8",
                },
            },
            ["0.4.60"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "0323f588a078a117bc9154eda18f9c4072d0de0a943d594a6db48440d9742cb6",
                    aarch64 = "6bcd686cb7e5e7133fab7bc9dd660fca85481ff3be4a5a50020019f196c9b99b",
                },
            },
            ["0.4.55"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "b03a9d345dd65e15d91f81e885ae87144c64153ffe6bd37f0d0414d37de9f055",
                    aarch64 = "7584a15a05f70af607500e09ddc2cf20842bc2b5138cba7364b19586c6659b95",
                },
            },
            ["0.4.54"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "e046ed9f6fb880b8f2da6845880af8ee619e9d377c0b576ba643585e92be1c74" },
            },
            ["0.4.53"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "fac322ac2d10e2c8de807e98925a40d7b2a95bcd9ab4d8a0b08eec2f5d359bcf" },
            },
            ["0.4.52"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "abfbe088c2ffb7588f1b5bf2d777e0dc45206f4dbba3d5af6c03ce4c165b7812" },
            },
            ["0.4.51"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "3814667c9265db58ffc5640680fd5db9afdad07eaca3847458a0dbe1b876eeab" },
            },
            ["0.4.50"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "1535ffc376ecbbca72a2672adc28d47237c13b475533e212797579ff3593a7a2" },
            },
            ["0.4.49"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "bcefa77762c2c958e69e20ac2c00d3ba09a26bb1568d0691253a4d635a59843d" },
            },
            ["0.4.48"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "0a13d849c13ede6017f8aab50bed000d92271de0a64d9c2586884410e2304040" },
            },
            ["0.4.47"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "8b79d3ac150a1a03e61440bf7cbc41d73512d9b20bf2dffe81c48420036548f8" },
            },
            ["0.4.46"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "fb7cc4c2eaa6461622ee8bae308f98ea4e209e7cffbe338e628d8811b5fce160" },
            },
            ["0.4.44"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "8f18b0a1b36bb85686157e560fe9ab4f081c395c3e34be9c6bb06ad8ad39e6b8" },
            },
            ["0.4.43"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "679a899d87d8d8218763e11b745f30ca7e340273745a904557d04c17b22a1c4c" },
            },
            ["0.4.42"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "1abed59e0d96c75d912fce4f39ecd2910fbaf0043491627e7b9986db6109cbca" },
            },
            ["0.4.41"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "196ffcdc19611808198ea6f43a6ce03061c56e712418ec267499b4727d56e876" },
            },
            ["0.4.40"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "02e47440aae74f8a8f6d32e001001aedc9742c36af048a3af604b1ae450257c4" },
            },
            ["0.4.39"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.39/xlings-0.4.39-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "beac3c49dc561527e56f62564f9229510389e11379640819c352af17e3567f71" },
            },
            ["0.4.38"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.38/xlings-0.4.38-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "55dfca43dcbbef31b20c1fb4aced545fb37ca8119ad816ff8bbbdc286c172129" },
            },
            ["0.4.37"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.37/xlings-0.4.37-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "4b63644ce3b7d17e598b01ce45ce593bf41b0e2f12644d80e20975a6c6448137" },
            },
            ["0.4.36"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.36/xlings-0.4.36-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "a818bd7493e24fa83edb8a3f142d5b96a37acf6a34949dd944d61791c0db2513" },
            },
            ["0.4.35"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.35/xlings-0.4.35-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "f5278472e25282c771b0bc08d00d6355e4b51b6fa7f54e61537dd9a8829a2a38" },
            },
            ["0.4.34"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.34/xlings-0.4.34-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "1ac30caada0045a6d6d2cd100d7e06fce632e8419c46131cc6d1b0bbfe83a599" },
            },
            ["0.4.33"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.33/xlings-0.4.33-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "d53274818b2c0dcb5b9c5130aeec0402c7df8eb4fc332bc6e109d760db81434e" },
            },
            ["0.4.32"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.32/xlings-0.4.32-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "c897c2c3e9c66e5f1cd48f8505f3211984446b2baec79d3b529c6a8490e39b30" },
            },
            ["0.4.31"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.31/xlings-0.4.31-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "bec1f92e59d2732fdadad2960459d788034468c3885c588b51c3bb1e0c9aa769" },
            },
            ["0.4.30"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.30/xlings-0.4.30-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "3ba999d0940e203a938efa9d122010b83584a7ce1438053fd87b175452b6ea86" },
            },
            ["0.4.29"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.29/xlings-0.4.29-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "3a2b86bc2e4b94ee9e0826e8d5288f08e17e142feb57501931fb1fd725585b2e" },
            },
            ["0.4.28"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.28/xlings-0.4.28-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "5b5447d33c483e586f445c56e73288d300f58074a3505be955760d3bf717a985" },
            },
            ["0.4.26"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.26/xlings-0.4.26-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "3de72252154104db605577ae1a8b5c2be2beb07158379c212188105f2fafe0c4" },
            },
            ["0.4.25"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.25/xlings-0.4.25-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "2471326289be9ccca5a66d80ca827f9aa1d27f108c8b94b6952c859fa3e6b366" },
            },
            ["0.4.24"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.24/xlings-0.4.24-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "a68fa8b874c712b9a7f469329cea6574a0d7857f42bdac701f7dbe8fad56f669" },
            },
            ["0.4.23"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.23/xlings-0.4.23-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "c123afe8d2576d14bace1400c2403f0d1c9f2d25ff5fc14a2fa98dbe7efee59b" },
            },
            ["0.4.22"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.22/xlings-0.4.22-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "0f14275d57c15b042919d260a28d0c39eac66e593fd39858e8ff7450df3d1b20" },
            },
            ["0.4.21"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.21/xlings-0.4.21-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "f9ddd2b60c998dacdb1ddc6f7af09aa1675854971944dd26f25e307e3853f78f" },
            },
            ["0.4.20"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.20/xlings-0.4.20-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "d7b250bc61019158ff5e1303572d82c2f8e20c36da44bb628cedbc61ebc80748" },
            },
            ["0.4.19"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.19/xlings-0.4.19-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "fefca02c7aee4f05c4c30b97fca4a5e22b842eab8d8beb802ae1a40d0b442de2" },
            },
            ["0.4.17"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.17/xlings-0.4.17-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "e34720c0657f010812c0ff4fbb07b23f4f0df9e97078c989c9861720088a8782" },
            },
            ["0.4.16"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.16/xlings-0.4.16-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "2c3f898ba12cb1311bd57c614fd001b52c6f582818723a24d7999960a09c61d9" },
            },
            ["0.4.15"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.15/xlings-0.4.15-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "ee3cddb490e345f02551a9ae16adf47bf0424c13eadb9bea453d8e4dea4d4967" },
            },
            ["0.4.14"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.14/xlings-0.4.14-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "4d5ba18fb5f8b32ec899c43c64719302445fe13eec952629f28cce9d8c400b71" },
            },
            ["0.4.13"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.13/xlings-0.4.13-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "74be30e988c82b9f2f3c44a48df2ae736aec6ad9ee05558351c3e37ee73088ec" },
            },
            ["0.4.12"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.12/xlings-0.4.12-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "efccd525bfc5259a6387c40b523a23c2803678a48ecd4285efa6badac15d6338" },
            },
            ["0.4.10"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.10/xlings-0.4.10-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "7308f5d65fb71773f1e3546be86c720e77ee21509b6a66dcee86ebf0239e8faf" },
            },
            ["0.4.8"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.8/xlings-0.4.8-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "983b1ce4aa5b0fc4707907a314b5c1944362f141c085e2129a0c0c54cd030451" },
            },
            ["0.4.7"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.7/xlings-0.4.7-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "e56d7fb5a0a44424ebd48ac4d5cb1f13abe6b296967b910c7ad2ac6e87c79ffd" },
            },
            ["0.4.6"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.6/xlings-0.4.6-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "b7a61b944f784f0865b1874085f1840432b5a5b0f2b994983ab654ddabde5f9c" },
            },
            ["0.4.5"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.5/xlings-0.4.5-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "2c1e1605376f0e427adbc0b070250af8843a000e1cb575be81265a7d742d75af" },
            },
            ["0.4.4"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.4/xlings-0.4.4-linux-x86_64.tar.gz",
                sha256 = { x86_64 = "bea197fe019dacc7062b54994aaa3d77ae92376eb60220d729d2f8e1de8361a6" },
            },
            ["0.3.1"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "babad8e8fc6e5dfb2b292663f8c7e01760b0d3b09ac8b42e0fd30af20211f8bb" },
            },
            ["0.3.0"] = {
                url = "XLINGS_RES",
                sha256 = { x86_64 = "72b98f11b53a5dc3c4bb052c5058479e0eaa0d78ecfacbe95cc5a7e340459360" },
            },
        },
        macosx = {
            -- Written by xlings' release (openxlings/xlings tools/bump_index.py):
            -- each version an XLINGS_RES entry with its sha256, and latest.
            ["latest"] = { ref = "2027.1.1.2" },
            ["2027.1.1.2"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "e11cfaa50f6fb137e01491668a35957e992bf4d8e8b96b3e347c90db0525c906",
                },
            },
            ["2027.1.1.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "d688623eb311ceca051bdc76ce278ad6522aecdb092aac634aee56eb904a1f79",
                },
            },
            ["2026.12.31.2"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "c251a76dd010df5c4a10f9b0469d27b06ba75eb1865855e8ec31fa1f1a8790f2",
                },
            },
            ["2026.12.31.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "79c3e0b3460eddda9c63d367baa641caeeb9b89b1573eab892ef780665edb18a",
                },
            },
            ["2026.12.30.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "fd648ea90ab232cb7bc4d8bda8ea33a64114dd6e4897ede5d97185804e491f52",
                },
            },
            ["2026.12.29.2"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "a46a7c25e20e711da69851fd466860d127d0c3679ffaa55a9ebe85665ed15422",
                },
            },
            ["2026.12.29.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "d519d3b74c560e4e39c86c010fd49bddb48c9a87838c37e8e05f1c9b81fe80a9",
                },
            },
            ["2026.12.28.2"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "b6d81ffd30fc8e30250401245c507c20fc65a3c54572c1398d6e191f48b5a462",
                },
            },
            ["2026.12.28.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "7ae582786034840cbc3a277dffaaf0ec8850ea75d8f20a1a377708fb7c26353a",
                },
            },
            ["2026.12.27.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "9981bb1696e9598843ae1e8fb2faa9ded26047ccdaf4ae280c56fb371e21dd33",
                },
            },
            ["2026.12.26.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "c802da944400758502394e6db8aa6c174575624446a30a73ab0d302394e083a6",
                },
            },
            ["2026.12.25.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "49b697b678775809fb2a1c5dd9051147f7c9afb859c7dc291a47d336e497c343",
                },
            },
            ["2026.12.23.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "33ab4124a38f3b6f6bb1cc06373602d6310ef464a99fd18488d2de8ae22749d4",
                },
            },
            ["2026.12.22.2"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "91b92038b8e40d93f500acaff9d586274b172bc8eb38136d757b3607ff7a2e4c",
                },
            },
            ["2026.12.22.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "c731470b3292e202c8e9a2a30c1c6280b7ec086d9048dc8f18e8dab5861fa5e4",
                },
            },
            ["2026.12.21.3"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "2921405d431c4fbbb5b86796ea044af56d25405ce93d2de9daeeebd84b710fb7",
                },
            },
            ["2026.12.21.2"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "c9ecb8c9027c84d187f9e82ed0e65f45962acf22babbb7be62061fbf444dfc4b",
                },
            },
            ["2026.12.21.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "ee185079abba0bf9cc7dac4be630d5013d584ff764270e1a64c7e4a2b9fbd567",
                },
            },
            ["2026.12.20.3"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "1c0f44fae1fcae909e5888352e3baa4acfe98d4b7fbcbd6ed65ae1fe1df65d84",
                },
            },
            ["2026.12.20.2"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "e836f99b3e6fa297d3dfda0a70350990be36db32cad192b140168838174a6ea0",
                },
            },
            ["2026.12.20.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "d85e95b9bb71d8b1bc0bc7a7707722adf60f0a08b763b2bda90f5e424b9afa6c",
                },
            },
            ["2026.12.19.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "77b3a550845959733d54ca5ace52866eb783f25acc4ad24137a0412f6a891a9b",
                },
            },
            ["2026.12.18.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "cb865c7421380119d96e8e66e8aac4aa8e289db9bd68e233a30acb62f062760e",
                },
            },
            ["2026.12.17.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "524bef3dc8531ea2850f0051f51fb51bce1f027767f3f4d43a2a6d4e9d4b611c",
                },
            },
            ["2026.12.5.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6a408e0266de9ea588da7ad64acab64fbd2692c892523eccab680b2920273c3e",
                },
            },
            ["2026.12.5.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "1166eef701fce83c18fca3e625d5e39cc45277deb15bc819a55667c301c3aa39",
                },
            },
            ["2026.12.5.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "1f2a88470dc9e7153ecc4e47a9095a3cbb8f90f00b73f3ad4c5b91d4bbb557a7",
                },
            },
            ["2026.11.23.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "f1ec397285cd9e7327a6ca1b25aa2d92afe0d708adc0570e5b0e29bed0b6ee78",
                },
            },
            ["2026.11.22.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8e69f24091568b0fb40549b262f9441dc7dbd8343180639c0d32f86a87edd05a",
                },
            },
            ["2026.11.21.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8c5a254ed6666c25a8426b673fdf0c1e9912db0a948dfd5a2d7968340802f2ee",
                },
            },
            ["2026.11.16.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "73110ee8d71f9c9625b7e9e61a00e98a7af283003e736782b2c7245c54cf2154",
                },
            },
            ["2026.10.26.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8d30a1a2a059c6006494ab2435f3fa0a37be92b9a7f403c369ce903f6e3e3f38",
                },
            },
            ["2026.10.24.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "68fb2f407a5a64303a73c162ec45f4ca08cf8814f345d472a0298843ca231459",
                },
            },
            ["2026.10.24.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a5c1a031737ca27deb413b339b698dc13bc812ef1ec6ee379fd9f57e0384e156",
                },
            },
            ["2026.10.24.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "77d33aa277b23d8c8e2bb540257f3be6bfd8206fc9682919430fbccc8eff6ef1",
                },
            },
            ["2026.10.23.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "b86599a7dd26025ee079e4232e39562be862558a574f399640d8b6bce62f68fb",
                },
            },
            ["2026.10.23.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "934ef47e0ffd3c77ab690763142f205a2306b8369738679cf6aafc58fcb5ef7d",
                },
            },
            ["2026.10.22.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "cf10351f02c368a8e7dc410ddaef7bb4dcb1ffd21caa9cf1f1865822751967b5",
                },
            },
            ["2026.10.22.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "5825730bb095e7e5e7762c438a868138acb313135e828fde2e853ba7d1c71608",
                },
            },
            ["2026.10.22.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "d4a8d3faceddcd16199887902db87b90bb80f69487deb9f89a8b618f30ec0300",
                },
            },
            ["2026.10.22.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e005706af23a46abc57aed5739891d1333c74692cfd41c020d4307c0420e4c21",
                },
            },
            ["2026.10.21.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "0b6ba0720dc0bbec4741e14cb5c79eed1b9712d641bbca90a9e023705418ab33",
                },
            },
            ["2026.10.21.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "5fb89fad9b635e58428b569bad32b58443ddfa9faffe188e8070fee3081175ad",
                },
            },
            ["2026.10.21.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "1ea26a459f1dae4b06e7d76f1c67f70bcd34cf211336ce1b6907e7b1ec253f21",
                },
            },
            ["2026.10.21.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "d63f2e3f312b6e145a51590f16cddc6384d67e4e15afb5213a7e407a33f73001",
                },
            },
            ["2026.10.20.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "3fed703e71bdfd6d484eca585561fa2c5d90e884d20a967f56ddfecec330e65a",
                },
            },
            ["2026.10.20.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "ec856e9fdb565e725f68de8192ab8faf32980a63770bbaf128f6f53cf80d71df",
                },
            },
            ["2026.10.20.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "225895332f761597753f6bc26eced7b85ee10057571291fbe4d4491e4d8d948d",
                },
            },
            ["2026.10.19.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "bbb70f2aa664b20797baf1b803bac83882cf8c35a961bba322447a5598f0bb11",
                },
            },
            ["2026.10.19.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "f184dba128c86dd1747a93586d3109ad47e072e06a8078b1543b3ad2c0b337c0",
                },
            },
            ["2026.10.18.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "33f484cd385963fe9c990935c01b3d8cbd466ff12e2534711e93a8469c67f824",
                },
            },
            ["2026.10.17.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "2f43ec820e0b40731eac6042786ea142c6ae4c2c9eab667a3d90ee97e9ae3e11",
                },
            },
            ["2026.10.16.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "fd5a926ffed84d793be0febd6a2ee9c5cdcdfd12097f422908a9b747c014d99a",
                },
            },
            ["2026.10.16.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e3024f6c5dc4aac04c7d8a8aff240b36725c92c4755706a9afcbc5450704a892",
                },
            },
            ["2026.10.15.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "5c783093b72cfffc28e0351f55e77d585baf595aff95ed971add4684d3f61bf2",
                },
            },
            ["2026.10.15.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "b58911acbd31232e16cd8bfda9d79b734e39a399415e3c9a2a9c3f5c7968a95f",
                },
            },
            ["2026.10.15.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "7d968cb11849a1c6a8bd56f65e4ff2a2b69790ec325d4b9a0a45fd22d6c2ec76",
                },
            },
            ["2026.10.15.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "3b01b39fb712900e43fc77b3e6a524ba6a148949f286a75a0cc77d21d86e6ec3",
                },
            },
            ["2026.10.13.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "1be4ffc09c54244179ab143e45b43f9b10475a513f88627edecb50581890b5e9",
                },
            },
            ["2026.10.13.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "ac14248288afa9bf32af928aa98cabe0a5a614f4fe1c8ea341c7f33792a7c471",
                },
            },
            ["2026.10.13.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "d895fdac51df77fabf2f5c94e0459557897c0ebe2600078b6a6faf39963c2ae6",
                },
            },
            ["2026.10.13.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a4585be98a36c071b947fc0531b8645fc1ccb682ce14f6e84c02b2fb7b2bb3fd",
                },
            },
            ["2026.10.12.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "d25267cdf744dd810d191f43bac8b5ca83f465123785d372cc3e31930eb24ea0",
                },
            },
            ["2026.10.12.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "62d2656cd54548c4130b7bafd8d9326d2cbb13fd87fa11d5117461ea4376d7d9",
                },
            },
            ["2026.10.12.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a45a220841e6ddea4cdf4ee3a3d2b16cc9abc97b39fe3bfa51c92b4ee7bd0d7d",
                },
            },
            ["2026.10.11.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "726e3a8c378d35967431ee15cee9797c03fe9115831644d4d4eaba3fdb6e0e94",
                },
            },
            ["2026.10.11.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e14725ba2567839d2c9d96ce8a90db87d493f089f6f4da083fa4878cfc7c51af",
                },
            },
            ["2026.10.10.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "2b551d7c545bf12c2b3bd5571e9206d94fb8f3896f98d43f4f8fa0d86b727ce6",
                },
            },
            ["2026.10.10.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "60be3faa3fbc4febc96c47546291fdf256ff46b0895ce951e06d82c967fc95fd",
                },
            },
            ["2026.10.9.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "4d145a582b4dcc3eac5689815f100e50f87dca0e443abd5bfc0c9076d5e98e50",
                },
            },
            ["2026.10.9.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "79d68efcb01c3bfc54da962e61c9a0ba9ba064203eaf7af4100a303c2ab2c653",
                },
            },
            ["2026.10.8.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "cc2ff1482d0d91d0560d0d43e7f8bbb30d0a5d4a1c2496a4cb2bb0ab3d03f8da",
                },
            },
            ["2026.10.4.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "39c4215ecad1730aed03cf561980a5b9166e2204507e924a07bff8c34bf28e7e",
                },
            },
            ["2026.9.30.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "077b64dc502822b12c33d956ecc5ffb26a15ed27700c115b2cedf0f8f49926d7",
                },
            },
            ["2026.9.29.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "f7ff14be4fdb6d249f7f6a710d00cda6887378d26ce317ddb2f516854a496e9f",
                },
            },
            ["2026.9.28.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "73d2f22cd2acb7856b7529e6f00457714a0810707cf21cff59b5f2a010430651",
                },
            },
            ["2026.9.28.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "f837a82871dee331cc5569f4b7e458a457631b381fa2e9eba5c6337983177764",
                },
            },
            ["2026.9.27.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "ee005aa243a771c5123380522492b149b7637ab83fda7442019275c2d10874aa",
                },
            },
            ["2026.9.26.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "1b466d0080ea98f836787f20597aa58dd19998733cf743d91e4fccd7e3f4c57d",
                },
            },
            ["2026.9.26.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "985877cb6be0f0054e4063bd4f3cd82d938b7406fbd2a6f7ea8c05b552a44be8",
                },
            },
            ["2026.9.26.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "409248b7c60baf5015ca464e72410f04e02e1e93f99282516ed0ff4ca5cfefa9",
                },
            },
            ["2026.9.20.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "bbdb103838992c49dcfb9919aaac39f88f0c6385c2ce562d37cf364182a71272",
                },
            },
            ["2026.9.16.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e1660c3c3e942e3b003ecf4ccbfb54f0692e4e51f4b0ba27c115f4e078f907d3",
                },
            },
            ["2026.9.14.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "4fa5382f8e6034f40e953cc92c23cb9df8d6da0321f210406cf990f13b527557",
                },
            },
            ["2026.9.12.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a034ac2d6c08b1905cea1d29ec4a6da945d932af9379390e01de6838c80d8ba8",
                },
            },
            ["2026.9.5.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "5d6299d4d6f708f1dd3745f1184ba2a39496b28a6c6afcb7e80b03b376c406a2",
                },
            },
            ["2026.9.4.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "1499d274cdbe0d00188d00a39ce96d62ed081b6318cd8365993daa4d47c0b480",
                },
            },
            ["2026.9.3.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "d1edec1aa0b54f0c9701c0eabb4a50fc1c77501c923795ee727c4bb0a86098c1",
                },
            },
            ["2026.9.3.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "14f2d7d6f8c3856dd461b0551d6d4beba91ee85e7e9dff2e827d1918776ee8c6",
                },
            },
            ["2026.9.2.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c0b0324537657770f3a767a33afa820ea0f541221144034b3367faf346fc5c82",
                },
            },
            ["2026.8.30.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "049ab736934909eba0d55a3f637455e24066ec766702d8272121a7712cf36392",
                },
            },
            ["2026.8.30.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "fbf1103f0ab29be0799e760ed068e0baa3b31518e31185eef92b393479b606fc",
                },
            },
            ["2026.8.27.5"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e7dea9ba90284aee97ac087994c8b8e52f9fc4fa0f983bf54768645de71ab88f",
                },
            },
            ["2026.8.27.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6fbafc3601dcd23d19a6cbc2bcb98c85be7692ced8c6a7d35b1138bf63118c52",
                },
            },
            ["2026.8.27.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "a52e0a50582f112d06c1666164cd76df10af5df9df2c9d6061afdc23dd19e943",
                },
            },
            ["2026.8.27.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "bda520da350ea091ccdae7e2a4b70deeb55da9bb1597c97213e8b01400c50c85",
                },
            },
            ["2026.8.27.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "5fc4485f4445cc77f8da55987487f3f23a6397fdafded8c6697924c56297bc94",
                },
            },
            ["2026.8.26.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6ec5d5593a0099894c42cdca6d6678d636b1b2b652ea89e793de75af3773c174",
                },
            },
            ["2026.8.22.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "93e6ba1f18d627f9137f2dcb6921100342e77eb6e2304aae493cb2fcc2a2d03d",
                },
            },
            ["2026.8.22.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "61cb6ef2adc96cfd924f9b4c6d8b0b665f7c247ebb2f0bc8bcbb069c6067653d",
                },
            },
            ["2026.8.22.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "dc2a21a41a1eb7d9c05f7ddf9bdc31d8dd7d0cd36e5195514507fbc0630f3a5b",
                },
            },
            ["2026.8.22.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "25f798fd37bb9132ac49c6757a92cd464bd4f725293bbe13e4f978ebbcfec6ae",
                },
            },
            ["2026.8.17.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e1b033c1dcc36ac9c5387cac5ad51f53a5c530ffd4b23605ff3e266b5906d0b6",
                },
            },
            ["2026.8.17.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "1e4dd5e9e3d65c4c49f3f8cc6eff3f6d34115e1f1259e694751bf514c54974a5",
                },
            },
            ["2026.8.14.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "3dc12cb2dba3f1bcf793f43ad02e7640d6da554c1fe9c73914c4480db3dec73b",
                },
            },
            ["2026.8.13.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "3ceebe049f075cf2a1cae05016139d4cb85e06a78757307e10533da940c2416b",
                },
            },
            ["2026.8.11.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "86af6fca499e8fdcf91873c3bacc70341881b229432913bb8d03fa75f7c175d1",
                },
            },
            ["2026.8.11.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "009882b1dad161301c484e6897de1c49d34d54b3f397ea56494c12bae967a72e",
                },
            },
            ["2026.8.10.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "10c5c44e573ab973e3da85a0f5dada74611c27681d3f2afed326ba6482014118",
                },
            },
            ["2026.8.10.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "73c12ffd40f65b0d1c4f6d9873bef67f8adad7ac01752d3baee66d94e0a6a762",
                },
            },
            ["2026.8.10.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "49808960ca2dab8566fc471f16ddf314cc7b80a287874dcef44fb052e02304e0",
                },
            },
            ["2026.8.10.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "4b1720a8b190efc890f6cfc6ef67b4886924f3cb4c5a74599582f6f62a0435d5",
                },
            },
            ["2026.8.9.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "db160b78b959534981f7e406705c33d4526a332b5737dffeebfb57524c026549",
                },
            },
            ["2026.8.9.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "66f168245ae1346163b232008b8d3d7469689c33392b2f4a4aec625380e68133",
                },
            },
            ["2026.8.8.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "ec2032c2f81ac3f12a288d94fc7e4c8d0964808943886c85dcc2cff962f3adfd",
                },
            },
            ["2026.8.8.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "0488e7c0411913eb0aeeb043fdb4a8aea701734427bdbf4b3c8c7e2d1fe91993",
                },
            },
            ["2026.8.8.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "74cebeeca832dc54ff078895e360ec0f909d88f714db3623fa8f6d4639cadc9e",
                },
            },
            ["2026.8.7.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "0f3cc594a0e9440e6fc1057f8c637bbe4900557e39aa669734c9fc730d9daa78",
                },
            },
            ["2026.8.6.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "4a959deca26a94e18a702d3f6b2b499648c98bea77c5a09e72d65fa1e8494221",
                },
            },
            ["2026.8.6.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "49708dbce39d199157e767aad37b561ec1cb153ea3b57f4c09536a3b5dafeed8",
                },
            },
            ["2026.8.5.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "3b04610ca28e1a634c960012a3c2296be90d3543738b48b522013c937eda5a53",
                },
            },
            ["2026.8.5.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8dbe4ec69239034a8180ca394b1bfc1e1f7e53a4d4c640e4464920007df8e917",
                },
            },
            ["2026.8.6.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c3b51d2e25d58a7a01cf4c1897137647f2ec22d66c40e5436434a66634b170c6",
                },
            },
            ["2026.8.5.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "ebd5881532520fc45d46e8ff6e8a92266dc5bf6b92ddab2f09b7f6c78d423e3b",
                },
            },
            ["2026.8.4.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "5cc0fd86b0da82bc540b4e6fd4cc215ce7981d07fd50636509c22a3eb52f4553",
                },
            },
            ["2026.8.4.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "6f8bef1c3853fa8bf9ff62afa286e3d128e274058fdba8835d5b9118cec64a3d",
                },
            },
            ["2026.8.3.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "dd166bd78acc82f76bf7f9f1846ae94dac38c9ecf465f6b9d4fa4fc0282d74b2",
                },
            },
            ["2026.8.2.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "d4bc974c4be18ade809b97c6d8dcd3d7cf791fcf694f1b2729b4fabd2e8db223",
                },
            },
            ["2026.8.1.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "82bcafa65c488d472119751060bddfce51e84201db4ed521c2bdd124b54ab74c",
                },
            },
            ["2026.8.1.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "175b91f304f1bdd3dbf036a46aa20aa5e9d3539b1e20e1ce275d3a2a0b88c548",
                },
            },
            ["2026.7.31.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "4565daf1e10a44c3159bf5f71a25af67c90f3489cb4e3ac0a5b8f2fb3d4e06e4",
                },
            },
            ["2026.7.31.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "91ca226e9e21b4155f45e027fe5ce757fc448ca05b1cb9e7e4f6096e16022987",
                },
            },
            ["2026.7.31.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "b547f7e4abaae6455379ccad62cf675d2d5b1ddd30de50f24c8bcd0c96a73587",
                },
            },
            ["2026.7.30.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "20738e954cdce2d6238eec023be5351be175a0d651366870572ae0c4cf4a4dab",
                },
            },
            ["2026.7.30.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "eeb46b6ca9640a49820b0dffba42752f62f1abbb969d9d90c550107781b8908a",
                },
            },
            ["2026.7.29.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c5c1c5e00273c81230384e457eb11d6ce96f86afb0283d50837a538c4002b82b",
                },
            },
            ["2026.7.29.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8d16ba5139a58bcac796c5512feaba2d9a4e13991fe01f46772ac7e12ccb122c",
                },
            },
            ["2026.7.29.0"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "99885836a1aba91b296f83133c2da37c615450a7ca8fbbe57a8baf10c8c58df7",
                },
            },
            ["2026.7.28.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "7f2c8a9e8f0ebcec8edec8b40cbd875e0e3befef79cacbac24b03acb4a827e22",
                },
            },
            ["2026.7.28.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "13c6287ffb24ae95eb2813ab3a1adcf8b659a8a0483b94c52fd06e917a90f4a0",
                },
            },
            ["2026.7.28.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "8abf0d499e90e85e86199f22210e8c0e88eb7159d0b1d468586859ee54eac1be",
                },
            },
            ["2026.7.28.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "b244c1e482dbfc23064fcdec5be466c4e89c3f6885e95126f5e5af8b6cb73b80",
                },
            },
            ["2026.7.27.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "9fad4bab1e5dedccb9429a64bddf7d19d823e69ebf275d613022b54636a534de",
                },
            },
            ["2026.7.27.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "0d06cd86c49ade655b736beb623a3bc7d864f5f0ad25b1540f5298385ee43bf3",
                },
            },
            ["2026.7.27.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "044a84bf7749fddf3bd000f0a0401752504ffd428650d6a39fcb0cf135ed89b2",
                },
            },
            ["2026.7.27.0"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c46b2538a359fb7e2d3f566c52aba1ae150dae28f35db4febe986ac5ce738c69",
                },
            },
            ["0.4.69"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "91dccc072aecbc91f1a4c67ec7c1011dd390fcf33c7dce7ec214c80237eaf6cb",
                },
            },
            ["0.4.68"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "3bb3cdb0d9b99ffefc340cc7877b34ff03caa2dcf4f0d28ae1bc78c3de9e4e74",
                },
            },
            ["0.4.67"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e5a3bf60834a7a5f4f7e040d60ebfc18eb2f225363276077b4f8624afc99b817",
                },
            },
            ["0.4.66"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "3a75ec304fed7808aed7461201f0fd027cda7ae544107d8eb65886d35ca5d15c",
                },
            },
            ["0.4.65"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "65ad3e3287de41905593a00216af1c493ba70db56d1f92fb9edc1021242309a8",
                },
            },
            ["0.4.64"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "c1668e0d25b30c59eb5c8159f91e90a4913a312830c8d67d91d7b018d7baea9b",
                },
            },
            ["0.4.63"] = {
                url = "XLINGS_RES",
                sha256 = {
                    aarch64 = "e58e585836c26861ce470c2d519f5bba6f641bbc8691c1d668070bafbeaf0602",
                },
            },
            ["0.4.62"] = "XLINGS_RES",
            ["0.4.60"] = "XLINGS_RES",
            ["0.4.55"] = "XLINGS_RES",
            ["0.4.54"] = "XLINGS_RES",
            ["0.4.53"] = "XLINGS_RES",
            ["0.4.52"] = "XLINGS_RES",
            ["0.4.51"] = "XLINGS_RES",
            ["0.4.50"] = "XLINGS_RES",
            ["0.4.49"] = "XLINGS_RES",
            ["0.4.48"] = "XLINGS_RES",
            ["0.4.47"] = "XLINGS_RES",
            ["0.4.46"] = "XLINGS_RES",
            ["0.4.44"] = "XLINGS_RES",
            ["0.4.43"] = "XLINGS_RES",
            ["0.4.42"] = "XLINGS_RES",
            ["0.4.41"] = "XLINGS_RES",
            ["0.4.40"] = "XLINGS_RES",
            ["0.4.39"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.39/xlings-0.4.39-macosx-arm64.tar.gz",
                sha256 = "cdae486f87c3b980186ed20d6ebf01fd1b4d725d2ae6984e3d6729a3b0b3cb5f",
            },
            ["0.4.38"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.38/xlings-0.4.38-macosx-arm64.tar.gz",
                sha256 = "48876b1fad4336ee00191d3e29e32e6b3689685850cc5848dba6dcf45996b628",
            },
            ["0.4.37"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.37/xlings-0.4.37-macosx-arm64.tar.gz",
                sha256 = "6764766092a7d558fbe97739ba9370cde37b8015148ac5a2fe67ffeee5c094c3",
            },
            ["0.4.36"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.36/xlings-0.4.36-macosx-arm64.tar.gz",
                sha256 = "d2db5ebfb9f7264a52269c5d825de24a5bf3ed6b6841948694538f1ecc7125be",
            },
            ["0.4.35"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.35/xlings-0.4.35-macosx-arm64.tar.gz",
                sha256 = "d6931c9d0e2872b95780d9a78776c3f669bc77ad808e4fdcf5fb691be3087b7f",
            },
            ["0.4.34"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.34/xlings-0.4.34-macosx-arm64.tar.gz",
                sha256 = "61093967c78e696e486c6db563ee27a951032cf4aa78474b9ec0bb4668a05fdb",
            },
            ["0.4.33"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.33/xlings-0.4.33-macosx-arm64.tar.gz",
                sha256 = "bebd55b99c6c5f310ecde180c55567aa91fb0a43c166d49377a501fb38221def",
            },
            ["0.4.32"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.32/xlings-0.4.32-macosx-arm64.tar.gz",
                sha256 = "0447ce52d2c4eb18da5d0501900ab65b394d8ca39a8ac0892335ae9cc890600c",
            },
            ["0.4.31"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.31/xlings-0.4.31-macosx-arm64.tar.gz",
                sha256 = "b5ba1d1f8977a4ade29906a1ae45e4c6b7628f59ce853fcb12d3f77a0b1d6eda",
            },
            ["0.4.30"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.30/xlings-0.4.30-macosx-arm64.tar.gz",
                sha256 = "c1cf411c20dcbe1fbf830230b6cc93ac787338745853b9ea6b55ffda3510626b",
            },
            ["0.4.29"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.29/xlings-0.4.29-macosx-arm64.tar.gz",
                sha256 = "75fe03a3c293e28050ca8ef0c98146c7d0f2c15aa533bdf04cbb317222cad0a7",
            },
            ["0.4.28"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.28/xlings-0.4.28-macosx-arm64.tar.gz",
                sha256 = "6938d2df1f60c778f54f269136c8fb62364bd06937ec5c09c46a2cdf0b8c0c58",
            },
            ["0.4.26"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.26/xlings-0.4.26-macosx-arm64.tar.gz",
                sha256 = "7cacbee2689c5581c24242f9b5b5e6bc75bf3e272eeb5189da5f14e815fe905f",
            },
            ["0.4.25"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.25/xlings-0.4.25-macosx-arm64.tar.gz",
                sha256 = "6040964f394a63f01a0f7a79301e85770643289c03dab334792ef2613882e24b",
            },
            ["0.4.24"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.24/xlings-0.4.24-macosx-arm64.tar.gz",
                sha256 = "07ca20caff3fe343b9f0d46785c25e9ce0f959f0ad16afe1b782cbb29dd7350b",
            },
            ["0.4.23"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.23/xlings-0.4.23-macosx-arm64.tar.gz",
                sha256 = "afd444f348806818eb75df3ae15687d8f6a221abb84a7907eadc0027c4b139b7",
            },
            ["0.4.22"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.22/xlings-0.4.22-macosx-arm64.tar.gz",
                sha256 = "e10f0c5b208104c5813956eebddc5f91e6b17a49232d85c2da914e9b9d2ef02c",
            },
            ["0.4.21"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.21/xlings-0.4.21-macosx-arm64.tar.gz",
                sha256 = "741116c67f8fc7c461a9d4b0b679218a0d0a652b7d774e29dd103c08599dac5e",
            },
            ["0.4.20"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.20/xlings-0.4.20-macosx-arm64.tar.gz",
                sha256 = "647edb71c63a116ef0df57ee4fef944c8063e7d1751272a8d5651917515c423c",
            },
            ["0.4.19"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.19/xlings-0.4.19-macosx-arm64.tar.gz",
                sha256 = "e973a897f2cd785deaab5ad76fd3d37564442483fe5128230c1ea54bbea1dd4f",
            },
            ["0.4.17"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.17/xlings-0.4.17-macosx-arm64.tar.gz",
                sha256 = "2a4237ad4d05302e4af31591a7473cfcbd746077ccc049b92edbedf2dee8317c",
            },
            ["0.4.16"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.16/xlings-0.4.16-macosx-arm64.tar.gz",
                sha256 = "4548743163b8cf7f43ff14f6f4583b516e0b4c62dc824812754799af9836d0c8",
            },
            ["0.4.15"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.15/xlings-0.4.15-macosx-arm64.tar.gz",
                sha256 = "307b5c72d035ffdc87a77efcc0bdb349f68082a7148e7f3d0fb65a7ed03dd640",
            },
            ["0.4.14"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.14/xlings-0.4.14-macosx-arm64.tar.gz",
                sha256 = "fc8747e6fbd32bacb513b467e71fcd4eb5f3457be2eb77d0c18f6b26e2c160b3",
            },
            ["0.4.13"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.13/xlings-0.4.13-macosx-arm64.tar.gz",
                sha256 = "d64625801bba3a6895b3f61b9dd3e4fecac67d2fecfac7379693bf1f2298864d",
            },
            ["0.4.12"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.12/xlings-0.4.12-macosx-arm64.tar.gz",
                sha256 = "2350db515e3c326320a3404a36bf2a7b30705d89028e89130b9456d45c6ddf79",
            },
            ["0.4.10"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.10/xlings-0.4.10-macosx-arm64.tar.gz",
                sha256 = "3b45256592eddf9e47bcaea9e4856183e5d3714fd5684016c04fa7529f889b0f",
            },
            ["0.4.8"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.8/xlings-0.4.8-macosx-arm64.tar.gz",
                sha256 = "a3159b72315bd8f71294b3554c4bde991da857fa87a9aa047ef8abf516a5a94d",
            },
            ["0.4.7"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.7/xlings-0.4.7-macosx-arm64.tar.gz",
                sha256 = "f45df49073c9aba50f211c10954b90726fc747efd383c5cd178a8727a30e5fe1",
            },
            ["0.4.6"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.6/xlings-0.4.6-macosx-arm64.tar.gz",
                sha256 = "c8e653da23a2c56f508b53c4c60066db5cc13b3e45a5897a17630e3d188f76e2",
            },
            ["0.4.5"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.5/xlings-0.4.5-macosx-arm64.tar.gz",
                sha256 = "dd4995cb951c1c45e145b05a57406676590948469a367fd15ce51f2ee7f5e574",
            },
            ["0.4.4"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.4/xlings-0.4.4-macosx-arm64.tar.gz",
                sha256 = "7051d331451e3f1ce9c9a8f35f4e4f14fd96b30912bcc944d46333ca9b6b0b7d",
            },
            ["0.3.1"] = "XLINGS_RES",
            ["0.3.0"] = "XLINGS_RES",
        },
        windows = {
            -- Written by xlings' release (openxlings/xlings tools/bump_index.py):
            -- each version an XLINGS_RES entry with its sha256, and latest.
            ["latest"] = { ref = "2027.1.1.2" },
            ["2027.1.1.2"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "e11cfaa50f6fb137e01491668a35957e992bf4d8e8b96b3e347c90db0525c906",
                    x86_64 = "e11cfaa50f6fb137e01491668a35957e992bf4d8e8b96b3e347c90db0525c906",
                },
            },
            ["2027.1.1.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "d688623eb311ceca051bdc76ce278ad6522aecdb092aac634aee56eb904a1f79",
                    x86_64 = "d688623eb311ceca051bdc76ce278ad6522aecdb092aac634aee56eb904a1f79",
                },
            },
            ["2026.12.31.2"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "c251a76dd010df5c4a10f9b0469d27b06ba75eb1865855e8ec31fa1f1a8790f2",
                    x86_64 = "c251a76dd010df5c4a10f9b0469d27b06ba75eb1865855e8ec31fa1f1a8790f2",
                },
            },
            ["2026.12.31.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "79c3e0b3460eddda9c63d367baa641caeeb9b89b1573eab892ef780665edb18a",
                    x86_64 = "79c3e0b3460eddda9c63d367baa641caeeb9b89b1573eab892ef780665edb18a",
                },
            },
            ["2026.12.30.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "fd648ea90ab232cb7bc4d8bda8ea33a64114dd6e4897ede5d97185804e491f52",
                    x86_64 = "fd648ea90ab232cb7bc4d8bda8ea33a64114dd6e4897ede5d97185804e491f52",
                },
            },
            ["2026.12.29.2"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "a46a7c25e20e711da69851fd466860d127d0c3679ffaa55a9ebe85665ed15422",
                    x86_64 = "a46a7c25e20e711da69851fd466860d127d0c3679ffaa55a9ebe85665ed15422",
                },
            },
            ["2026.12.29.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "d519d3b74c560e4e39c86c010fd49bddb48c9a87838c37e8e05f1c9b81fe80a9",
                    x86_64 = "d519d3b74c560e4e39c86c010fd49bddb48c9a87838c37e8e05f1c9b81fe80a9",
                },
            },
            ["2026.12.28.2"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "b6d81ffd30fc8e30250401245c507c20fc65a3c54572c1398d6e191f48b5a462",
                    x86_64 = "b6d81ffd30fc8e30250401245c507c20fc65a3c54572c1398d6e191f48b5a462",
                },
            },
            ["2026.12.28.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "7ae582786034840cbc3a277dffaaf0ec8850ea75d8f20a1a377708fb7c26353a",
                    x86_64 = "7ae582786034840cbc3a277dffaaf0ec8850ea75d8f20a1a377708fb7c26353a",
                },
            },
            ["2026.12.27.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "9981bb1696e9598843ae1e8fb2faa9ded26047ccdaf4ae280c56fb371e21dd33",
                    x86_64 = "9981bb1696e9598843ae1e8fb2faa9ded26047ccdaf4ae280c56fb371e21dd33",
                },
            },
            ["2026.12.26.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "c802da944400758502394e6db8aa6c174575624446a30a73ab0d302394e083a6",
                    x86_64 = "c802da944400758502394e6db8aa6c174575624446a30a73ab0d302394e083a6",
                },
            },
            ["2026.12.25.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "49b697b678775809fb2a1c5dd9051147f7c9afb859c7dc291a47d336e497c343",
                    x86_64 = "49b697b678775809fb2a1c5dd9051147f7c9afb859c7dc291a47d336e497c343",
                },
            },
            ["2026.12.23.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "33ab4124a38f3b6f6bb1cc06373602d6310ef464a99fd18488d2de8ae22749d4",
                    x86_64 = "33ab4124a38f3b6f6bb1cc06373602d6310ef464a99fd18488d2de8ae22749d4",
                },
            },
            ["2026.12.22.2"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "91b92038b8e40d93f500acaff9d586274b172bc8eb38136d757b3607ff7a2e4c",
                    x86_64 = "91b92038b8e40d93f500acaff9d586274b172bc8eb38136d757b3607ff7a2e4c",
                },
            },
            ["2026.12.22.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "c731470b3292e202c8e9a2a30c1c6280b7ec086d9048dc8f18e8dab5861fa5e4",
                    x86_64 = "c731470b3292e202c8e9a2a30c1c6280b7ec086d9048dc8f18e8dab5861fa5e4",
                },
            },
            ["2026.12.21.3"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "2921405d431c4fbbb5b86796ea044af56d25405ce93d2de9daeeebd84b710fb7",
                    x86_64 = "2921405d431c4fbbb5b86796ea044af56d25405ce93d2de9daeeebd84b710fb7",
                },
            },
            ["2026.12.21.2"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "c9ecb8c9027c84d187f9e82ed0e65f45962acf22babbb7be62061fbf444dfc4b",
                    x86_64 = "c9ecb8c9027c84d187f9e82ed0e65f45962acf22babbb7be62061fbf444dfc4b",
                },
            },
            ["2026.12.21.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "ee185079abba0bf9cc7dac4be630d5013d584ff764270e1a64c7e4a2b9fbd567",
                    x86_64 = "ee185079abba0bf9cc7dac4be630d5013d584ff764270e1a64c7e4a2b9fbd567",
                },
            },
            ["2026.12.20.3"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "1c0f44fae1fcae909e5888352e3baa4acfe98d4b7fbcbd6ed65ae1fe1df65d84",
                    x86_64 = "1c0f44fae1fcae909e5888352e3baa4acfe98d4b7fbcbd6ed65ae1fe1df65d84",
                },
            },
            ["2026.12.20.2"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "e836f99b3e6fa297d3dfda0a70350990be36db32cad192b140168838174a6ea0",
                    x86_64 = "e836f99b3e6fa297d3dfda0a70350990be36db32cad192b140168838174a6ea0",
                },
            },
            ["2026.12.20.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    aarch64 = "d85e95b9bb71d8b1bc0bc7a7707722adf60f0a08b763b2bda90f5e424b9afa6c",
                    x86_64 = "d85e95b9bb71d8b1bc0bc7a7707722adf60f0a08b763b2bda90f5e424b9afa6c",
                },
            },
            ["2026.12.19.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    x86_64 = "77b3a550845959733d54ca5ace52866eb783f25acc4ad24137a0412f6a891a9b",
                },
            },
            ["2026.12.18.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    x86_64 = "cb865c7421380119d96e8e66e8aac4aa8e289db9bd68e233a30acb62f062760e",
                },
            },
            ["2026.12.17.1"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                    CN = "https://gitcode.com/xlings-res/xlings/releases/download/${version}/${name}-${version}.okb",
                },
                sha256 = {
                    x86_64 = "524bef3dc8531ea2850f0051f51fb51bce1f027767f3f4d43a2a6d4e9d4b611c",
                },
            },
            ["2026.12.5.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "c4e7548d23ad84362dbda09f5a3407869968ff9b84a401496facc1b2a60aaa3d",
                },
            },
            ["2026.12.5.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "41636163b7b99c57a278cc1fcf8eab27de5fa3079c3a7b37d28e69417adbc236",
                },
            },
            ["2026.12.5.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "3d0f3f842331314ef25a73f0d109d607366cbf983ddbd671584b5c8568b4532d",
                },
            },
            ["2026.11.23.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "38dbcef5ed1ce8e4ba860bbfe6d0ce8ad8e49dfadbc90e38009447682bafd0d1",
                },
            },
            ["2026.11.22.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "bfea52372d2845fb82d50b7b3439fc8a6a73885a32c2a866855ce0d790664f5f",
                },
            },
            ["2026.11.21.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "c37479f1bda4f67b8edae02a40ac0e86ed3e7cb0399423e12732a7b2813eb974",
                },
            },
            ["2026.11.16.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "97931ec3b274c76fcf1013accfe751ffd3bbe4fd38188ec01f8564611205174b",
                },
            },
            ["2026.10.26.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "d87d93b44f61014dde18952afe7d55f6c1889bfd1d7bf35b3412a1ceff6421bb",
                },
            },
            ["2026.10.24.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "110282fc013641a66556885016e5501fa763c4a9f6fb52f40f5cc06d00f5413f",
                },
            },
            ["2026.10.24.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "69d2520802d94d78b279d54281103fdaecbf5f89b6b5013ccb01fd9fb94c58c8",
                },
            },
            ["2026.10.24.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "69ea0b2128a28f9542d7c3c6ea24ff48f10cb7c8b35324a4ba6ceafb9cfeb312",
                },
            },
            ["2026.10.23.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "603bd3a85de64494978df3bc4ca4decca31a3827071c4e918ceabf43483c32c5",
                },
            },
            ["2026.10.23.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "63cd481606689de5f978828e0962d21b976575444bc45fbe886a75eae3b1e6a8",
                },
            },
            ["2026.10.22.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "af21a8e6a62dc20ce4eb2162de6b2b988a40824ce7ea45194d6fc1982f99d1aa",
                },
            },
            ["2026.10.22.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "ad7460421929fbde08b54dab22f2286352eaeba5b9801d085a4d0f6e188add8a",
                },
            },
            ["2026.10.22.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "5a434b11a288840fe6b83df8dd265c8ca80847a58305c07590498ed199b5ddf8",
                },
            },
            ["2026.10.22.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "c10ba0463bed38d7e8389bf69d2e6e1aac0a62d90b4ad61af0912e1d5067e2f3",
                },
            },
            ["2026.10.21.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "c7c57b98ee348a3fb687d9c907aab398f4fd9f65bb95be0c451f2d207960f45e",
                },
            },
            ["2026.10.21.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "23102ae65128a1ad1ca36576cbc4ee3574941c4315252ecb92d50ea87e556ce9",
                },
            },
            ["2026.10.21.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "bbe8c77da0848b0b8490f449f9c129539d1a010f5aa8f00f2dfacc790e80976b",
                },
            },
            ["2026.10.21.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "129bcb5a06bd503832944d061664129de202d6053cc1debe3728489f47855124",
                },
            },
            ["2026.10.20.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "243cd0677ccfeb24a4da58148dc80a790f0128b184a1cec46ffe9a25238a26c7",
                },
            },
            ["2026.10.20.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "3558248a3193d0984a30c5e977e0ef7034e58c3786d7d9ab8c66e11234690be1",
                },
            },
            ["2026.10.20.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "2768cf84f1aa7e9842e59fc355e5aad66348e480c5e71531218d3439b755cf4e",
                },
            },
            ["2026.10.19.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "b2e201502898308d74a1da2d77b76b334213db3e3dec6a824b83c7a16aa40d0c",
                },
            },
            ["2026.10.19.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "2a351700389208ed15a901bea9623e0bc9a2b8f754a3c7b18bf14e0cb1f8f58d",
                },
            },
            ["2026.10.18.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "43c053d05244e85e920f9a0add8a8813730740216404763b3605bcf5cdf6621a",
                },
            },
            ["2026.10.17.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "aeb05c1797185c498dcb893ddeec1aa462fed04ae1d9b4a64c68966897571e11",
                },
            },
            ["2026.10.16.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "8639b7a60bdc19712b40ae54c0be26e6c2c069d0e041b735598caef60cd0507a",
                },
            },
            ["2026.10.16.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "54bf4952ed7e8ccb197203d5a9a700ef0364aefcbc75a3ea9d47b26515f8ebad",
                },
            },
            ["2026.10.15.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "25cc445aedd3476a05780c6f2858615d27179e4a3f753c82dc501e8a60832d49",
                },
            },
            ["2026.10.15.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "a7a8e39b411714406428183ebc9c4bcb6a9949d962c5bc2bb27fdea7d468dbb7",
                },
            },
            ["2026.10.15.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "0a0a9b1dcc69a5ace7e29a2def9ea9ab9db18d560bfaa22b175bb434a589f1c9",
                },
            },
            ["2026.10.15.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "c5a24443dd6b040b1959fbe50c4fc101ce6ab6f1fbe14a01645013e56922adcd",
                },
            },
            ["2026.10.13.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "22b0d64c908e8904f6422fcde95387d25c2fb0a27128520c318dff8dde5b3ce4",
                },
            },
            ["2026.10.13.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "724b659b6b27912a054210861979cb355aca77cb4a4101b9c435a888673cde11",
                },
            },
            ["2026.10.13.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "5c4d1462c235c3a4cf4cb58bcd260ebdc77ae50301e358c0e08cfa7336267916",
                },
            },
            ["2026.10.13.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "44670204ddf9345b2f5b48521f148aeb778673e12304cfccb49236c0fc11b60c",
                },
            },
            ["2026.10.12.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "aae5028fd86c4e204e9e353a424ef19c3715415355cc6780d173aeadec661fa6",
                },
            },
            ["2026.10.12.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "0e70999820844de97ea661bfeee903de7ebd75b2f902521e94a7f639e80ac506",
                },
            },
            ["2026.10.12.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "8fea09371e12676b0e6bc1487d8cf104cff26a34acee2f90e3925a9a82b76d33",
                },
            },
            ["2026.10.11.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "57b83b5cec381f2b2407cb907ab7313d5577537b19212665077af1564999fb16",
                },
            },
            ["2026.10.11.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "f3576e6c0ceaf9b8232c9f934dd2237c5f63ab2b1b9de116371987551a2a3e15",
                },
            },
            ["2026.10.10.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "77b6f3b7de90978b7673e984a7d48f5ad78bc70e9a76af56d8fd2744217d1340",
                },
            },
            ["2026.10.10.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "b1b0c97cc0460338dfce75d16b2d65f80f20175e4c03fbd9d3a35a5bbd6dad2b",
                },
            },
            ["2026.10.9.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "0eed56673b9fb1d7f3664ca0118de6e46fdc27b717928dc11fa15339a5b6bedd",
                },
            },
            ["2026.10.9.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "403699fa744817d7d36b79a2f8bed6f91ee89534b5458dbceec01edf7535ffa4",
                },
            },
            ["2026.10.8.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "d4844ca3fe9c977dbdaa2800ee9b4eaca6a2e5ed1c3784d55d13a5a13d76ffca",
                },
            },
            ["2026.10.4.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "2903a1e498939cb781d07a6c6910681f3a49bb1e1a9ec74cb733f385b82e6d49",
                },
            },
            ["2026.9.30.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "541c2b7323ae58997a10a53093fe484a213711d068402cbd88862ce4ba552ced",
                },
            },
            ["2026.9.29.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "32d09f542626144421ed4d61b8b9c09197c6e73a04167662e415a2793663772e",
                },
            },
            ["2026.9.28.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "93d4dccda01c719ad6c1471648c29d26f157fe185e52624ddbbf678962488f0b",
                },
            },
            ["2026.9.28.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "5cc3adddaca6499ecafa2f6066cb63bb14b6ffb32f98128e475761192004ec27",
                },
            },
            ["2026.9.27.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "b4c3e861f0ee26d3d64411375b89c75cb59ea817f4a5d5d0cf0d2b93b5d568c3",
                },
            },
            ["2026.9.26.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "75c7d6ced9d37c86b2b88c430d24fc22c5285cbd0e5973574c2c8d73b5a9c05c",
                },
            },
            ["2026.9.26.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "5607a1ed52fb7195a292555b03f67007ba30cd228c39badeec367899525cdb4c",
                },
            },
            ["2026.9.26.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "9dc6e820a2240881792689e6dc06155916bced4c3389449745dfe347facf5439",
                },
            },
            ["2026.9.20.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "0232d856f471367936800b2f096145ade2a7efd580ff6741d363177718aa7be3",
                },
            },
            ["2026.9.16.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "2101efaf67cfde52505eefc94b0835e70085abbb4bcfcd287a1cb58c895612d1",
                },
            },
            ["2026.9.14.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "78149bd136e998bee2a9ea87871d83054566f74e3c08a315c5e1895c46ab1e6f",
                },
            },
            ["2026.9.12.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "9a25a28ae2fa7357f88fe9ec5161c42a39b1a297509d6c1848a840177aba54c3",
                },
            },
            ["2026.9.5.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "762555e0ea0206cd35bf354ef8bb2f1f197d0d4ffdc98e39852550171d06e55f",
                },
            },
            ["2026.9.4.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "b698a46933a85e6ab6c2c893dc66117164ca6fb0a898d8a8522d2d431331578c",
                },
            },
            ["2026.9.3.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "438d88defb9924a49aaa7f10fa091bc8b047463a49e40944941b39d5cb8d5962",
                },
            },
            ["2026.9.3.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "6e75039214f9ad08230be478ac2daccf6c36b760820e5f35b4d0d1dc1bd86903",
                },
            },
            ["2026.9.2.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "4c82b2cbd57ec46e57265c75f0872990d6a9c15b095c5f9ae33a6254234a0465",
                },
            },
            ["2026.8.30.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "2724298082f228e00256574786cf578b6645d0b054463646c956c7fa5089572d",
                },
            },
            ["2026.8.30.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "f0114f3050bf00409342d095f517e3012592b2515f011a57d2dd885306d1f405",
                },
            },
            ["2026.8.27.5"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "1e6d5ba4380d3423ce428a1540541a0d40fcdf476f3632ae2513942c8b855524",
                },
            },
            ["2026.8.27.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "be553b294a59f08a5ce467d9b5e2cc76299dae01ea472dbf89ae109f290ed73f",
                },
            },
            ["2026.8.27.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "576cdb47fbb8a0bfeb9a93e53651de5ffc5000bdfe64947b4f038c660b1bb389",
                },
            },
            ["2026.8.27.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "6f37678a569089a04101ee9aaf2b1b84460c21f5ee1c43b7084e3ab3cc8df6b6",
                },
            },
            ["2026.8.27.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "9bcc981300f7a947d11d5fbb60353273986201a50dd56bac9ebacbd4b2479e29",
                },
            },
            ["2026.8.26.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "458a0b5253fe126a8fd625f17dae26c062c7b0c3e53f4052cd9a1ad1bc2c09fe",
                },
            },
            ["2026.8.22.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "0535bc178a0ef1e458a30396cb8d40e01c066456684266f771b25556f240a112",
                },
            },
            ["2026.8.22.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "35b1cf016da08598fd3633a68b2c760f53b1b204b85686435daaf23055b61af0",
                },
            },
            ["2026.8.22.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "a86e6ea8835ee7b0210a98af52010b9b0ff3515811689ba6a6199db5f5a74660",
                },
            },
            ["2026.8.22.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "2b0056ee7f1da8805b58f5aa209206e0bed57ff74bd330f22a9c23b8f19b73ce",
                },
            },
            ["2026.8.17.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "7df63bdff2c01f8a295e5054e79e2037e02c0c2c8624d8740ea931602f36e3ec",
                },
            },
            ["2026.8.17.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "938bcfbdd539619e3be8bf961af2f2366e3c27e7c78cee1da5e7b5e7e7e3590e",
                },
            },
            ["2026.8.14.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "0bc38d6a0f57eb979e55b49b05b03bfad999db32bfdb849fee4bf388fb8069cc",
                },
            },
            ["2026.8.13.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "663a860915f7c100ec1bb9162553544a3a5432869eeb6972ba12c0b2e28065f2",
                },
            },
            ["2026.8.11.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "aac2f8afe9d1be28a4a3d4e82a94cb1f0b653b2173e41bea058dfcc61550f2f3",
                },
            },
            ["2026.8.11.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "d488cdefdf0029ad8ddc4095c456e4ebf8bf1efb3637e1fe562f4932c1b8903b",
                },
            },
            ["2026.8.10.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "186bdd8b112f70ef298bf9b99e5b1cf09645784bb8a7ff7598a1bdeaa218228c",
                },
            },
            ["2026.8.10.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "4ba68e08983737a931638882de5b178843a50479cfe1793cc978ef32fee2087a",
                },
            },
            ["2026.8.10.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "8c608a1c14869d636e75fba5d0dbeb192e9f6b540a2886e317beae5db9e97d89",
                },
            },
            ["2026.8.10.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "8d7dd57509942e5475224a9940288c781cb8c01b3ef4065c5d0b9623cc044218",
                },
            },
            ["2026.8.9.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "fcf2662c5c3b944b531c24151d69b7d596472337595fa2fbe2d4ccf128967d4a",
                },
            },
            ["2026.8.9.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "e540e38df9413e14e0e08c8142e85ffc5f3daa198ad8184384cf93b96ee69240",
                },
            },
            ["2026.8.8.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "aa97fd8a5a5de6adbf0b48ad118c22e833d75d0a95555b00b1bf42f286182345",
                },
            },
            ["2026.8.8.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "ee184d45f9de698787cbaa71c1308b47eb25200c88320b01c3173e16bf3d7f88",
                },
            },
            ["2026.8.8.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "b6d3f5b89883840ad31b39d8326d29947c93ddfe44ea1bf02b53f71ca37db9ce",
                },
            },
            ["2026.8.7.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "f6e4ee883db1a80124035ce4f7becc7c6cbef49d4f30e1ef252c1f7e5d905214",
                },
            },
            ["2026.8.6.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "6100d8bb01df242d9e93ffd370dfc7275898fc35aa89546466f5716cdfaf36f5",
                },
            },
            ["2026.8.6.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "b628a89af6a6045e8f8a4e6652a0c54d1543660bf4321ea284d4ea62aae4c5af",
                },
            },
            ["2026.8.5.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "0739a51c2510641c0e381f19ae6a7f63f43402300b669f4165ae97cdc9f8fe47",
                },
            },
            ["2026.8.5.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "b78ed8a9590e9d35f4d40b154cf46b8a4179b5f03cf080032920a8b4dcff0711",
                },
            },
            ["2026.8.6.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "c0e52482cef4098132e6202c1a6e545f9cbfd99c7313c789abb710c6198320d1",
                },
            },
            ["2026.8.5.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "02e28b107ef96458ab263f3682b243ffccf10c4b198a0996844fa8b6eb30343e",
                },
            },
            ["2026.8.4.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "52bf7c074afaa044a3a57ecc89ff449e98986ce041d3c2ffd900ba67a98a96b1",
                },
            },
            ["2026.8.4.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "4e745e7d4fd87521bb32d8fa5f742b3e4a7d1bf0914c28b5b96565ed0d8f2be9",
                },
            },
            ["2026.8.3.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "a3987f35ca0ad11e2f1673972823b0372edfdb89d18a3144ddbda817926ff982",
                },
            },
            ["2026.8.2.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "7914da1fd324cfc6aa1218cd006d0aa69606534c27e24a00a6d98717da38e82a",
                },
            },
            ["2026.8.1.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "57f90c4d42f253b3907a1c533e300e54cca67349dd20c10a65859e316b3fb02e",
                },
            },
            ["2026.8.1.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "bea17e93d47f6d443800faa73b0dfffe9257c453d9d8a4ef989f799b9bd99a07",
                },
            },
            ["2026.7.31.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "f1b2ccd2782151071c1b5c44b98d6fe8c8b59aac314723fd43895e3a6542ebc0",
                },
            },
            ["2026.7.31.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "2be81ebb04ba98e8b1235433d763764eba67321e6d744e734a847029ad14a709",
                },
            },
            ["2026.7.31.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "70cad225438a4312980b2ac145e2f642d82f245f2fc95b03f21f6b2539def7dd",
                },
            },
            ["2026.7.30.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "daa5c7bfd59187b69fde495ab0290867f9df8c9d30ae978842bbaa41c4dc7d1f",
                },
            },
            ["2026.7.30.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "3bc24fda20f3ad624e278c482243141663a4f4b925699180f2ee60ac0d5f2e72",
                },
            },
            ["2026.7.29.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "e10d4a68e3ec372b4efb2481c4c64f57561fb5663101a2bf30bdf6d04910c3e7",
                },
            },
            ["2026.7.29.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "2bbf636a773cc8d207abe0322a8fd615d7cd874f73581f8828a6b7fe5c9bdd43",
                },
            },
            ["2026.7.29.0"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "fc815d4f3e82679efc28ad2ee38f8664717fc6a39a3da9d3a3a841ad3483effd",
                },
            },
            ["2026.7.28.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "f586498aec5e77ba515b83c4f938f4e17854c990d1f2d6cccbebfa271efbe403",
                },
            },
            ["2026.7.28.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "9e96a5e81502a83bef55e6d249cf09730f075034e53297b057f69a3526aa4353",
                },
            },
            ["2026.7.28.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "632129de3f5a8e58e99749ceebc66bd6883da489b21e103239aee1ba0e4bab08",
                },
            },
            ["2026.7.28.1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "88078bd30832f0dce2301f648adc5a9be6bc0c93ae1522be878129058d7643d9",
                },
            },
            ["2026.7.27.4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "8a4bb447e0c13e95da264fd332fa6c4854da2941e9ebeceff8a601f6bb6e53ba",
                },
            },
            ["2026.7.27.3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "f677268dd194f703dcfd7cf0ce3cb635fa5d4e4ab123a2cec2a08e5532ccb170",
                },
            },
            ["2026.7.27.2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "e11292ad4f202a4ad67de2944ab67fb8a172320562ccd26864f0eb8a7d02951c",
                },
            },
            ["2026.7.27.0"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "fb5996a85c4dfc0c757ce3b29458911bf765f75f4d28d4f043ad330622243a9d",
                },
            },
            ["0.4.69"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "17737aa0f30a42391d8f8a1fb5b787c28362d44efced8bc5ef0972ec3e56ed05",
                },
            },
            ["0.4.68"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "722fda47717b4c60d927ecf25bb278430321bb2200c89938fc45ca9a3b86330e",
                },
            },
            ["0.4.67"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "96b5b720fe326836ba85f639444be6fb463a2beef8c14408b542303affc84222",
                },
            },
            ["0.4.66"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "9e85f5a2749e97710895c98d4c882b358b82e50a95fee77ceb80ac2249208fb6",
                },
            },
            ["0.4.65"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "aa37912dd708f14bd3f94e6ba1b062d330938270b2ffee4f6da28ae53d5c7850",
                },
            },
            ["0.4.64"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "9b76dd6d1f3f4f4d5054c158afcfbd62136dbcd8a860e87537b26c1fcc242b44",
                },
            },
            ["0.4.63"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "0ec7845bcc346439c46332676cb8430cea8384f31ee67256df5d58f38a08fe1c",
                },
            },
            ["0.4.62"] = "XLINGS_RES",
            ["0.4.60"] = "XLINGS_RES",
            ["0.4.55"] = "XLINGS_RES",
            ["0.4.54"] = "XLINGS_RES",
            ["0.4.53"] = "XLINGS_RES",
            ["0.4.52"] = "XLINGS_RES",
            ["0.4.51"] = "XLINGS_RES",
            ["0.4.50"] = "XLINGS_RES",
            ["0.4.49"] = "XLINGS_RES",
            ["0.4.48"] = "XLINGS_RES",
            ["0.4.47"] = "XLINGS_RES",
            ["0.4.46"] = "XLINGS_RES",
            ["0.4.44"] = "XLINGS_RES",
            ["0.4.43"] = "XLINGS_RES",
            ["0.4.42"] = "XLINGS_RES",
            ["0.4.41"] = "XLINGS_RES",
            ["0.4.40"] = "XLINGS_RES",
            ["0.4.39"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.39/xlings-0.4.39-windows-x86_64.zip",
                sha256 = "b6b83a6b627682023a07e7ceca7f6b757cb3a82eaba7bc4157081d1435e9d376",
            },
            ["0.4.38"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.38/xlings-0.4.38-windows-x86_64.zip",
                sha256 = "982b13a430597556fe824142a2af53cab26f52d787f80524cbe126a61d993295",
            },
            ["0.4.37"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.37/xlings-0.4.37-windows-x86_64.zip",
                sha256 = "5f8f341a1efaa89ed5d9df5ff0e77a1a58e6ee4270e7d9e299d8119557fea45a",
            },
            ["0.4.36"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.36/xlings-0.4.36-windows-x86_64.zip",
                sha256 = "959d75e8fbcba3f671670071342d57342823b67a518a6cf99251be9d768c74ce",
            },
            ["0.4.35"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.35/xlings-0.4.35-windows-x86_64.zip",
                sha256 = "944313bc644b15fbb5be8e15e4c7bdba1616940cb8e42c70953f7cb5e8a06936",
            },
            ["0.4.34"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.34/xlings-0.4.34-windows-x86_64.zip",
                sha256 = "8d7159309dca16153bd046cc226f3ce49966a1e8cfb6f6614695203e8185a595",
            },
            ["0.4.33"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.33/xlings-0.4.33-windows-x86_64.zip",
                sha256 = "e8fac2b9d22a626115b10376ebd325f8d9d703a9f494c02e3951c922cfb8a593",
            },
            ["0.4.32"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.32/xlings-0.4.32-windows-x86_64.zip",
                sha256 = "b03c60a150946f3f27ad3fe281732d29785f9950a4824748e54fe682f8495abd",
            },
            ["0.4.31"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.31/xlings-0.4.31-windows-x86_64.zip",
                sha256 = "9aeb660dc5a643b3edb3a150d06e2f2308737356ea4b07d03dffcbdc8ec3d0b7",
            },
            ["0.4.30"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.30/xlings-0.4.30-windows-x86_64.zip",
                sha256 = "d5ab6bf2e50457467a265b6284e0f169e7b1fca13b37c6b5254b98618c1d5542",
            },
            ["0.4.29"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.29/xlings-0.4.29-windows-x86_64.zip",
                sha256 = "03e8d7bbb3bf247cbad00781dbe43ae82a42527ac9ffd5d0e278ed0b3312f10f",
            },
            ["0.4.28"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.28/xlings-0.4.28-windows-x86_64.zip",
                sha256 = "1b6f85f48e0528a3965abb12dda71efd9becd07a49ca0ee73b863857e2e46864",
            },
            ["0.4.26"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.26/xlings-0.4.26-windows-x86_64.zip",
                sha256 = "11dd26f10817e347658ef449a66e311328db2a97d214caf31f390a9a5c2d209b",
            },
            ["0.4.25"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.25/xlings-0.4.25-windows-x86_64.zip",
                sha256 = "85c21d087113cd91bc78d07f84a7b70f3e0c67038955879d809c66787cbf94d1",
            },
            ["0.4.24"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.24/xlings-0.4.24-windows-x86_64.zip",
                sha256 = "9b96bbfb122806b3cef4e1f320f26feae0719dd5463ebaa92af3254e86f96929",
            },
            ["0.4.23"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.23/xlings-0.4.23-windows-x86_64.zip",
                sha256 = "57998a651466d8730bdbe018824a24ea3cdb3bae007c92c2b31ebf10c9a29354",
            },
            ["0.4.22"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.22/xlings-0.4.22-windows-x86_64.zip",
                sha256 = "14937c221c8daa51b2f7889531874cd2df3233bef379aabfc25ec2ca7bdd7289",
            },
            ["0.4.21"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.21/xlings-0.4.21-windows-x86_64.zip",
                sha256 = "06b6c6a4126111527a422cb73b5b7995d829150fa63d8d37adcd763f093df9a8",
            },
            ["0.4.20"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.20/xlings-0.4.20-windows-x86_64.zip",
                sha256 = "409aa41fc88b831439a8495e7846921e5cc0167ef0987618bcc2dcca80d358d0",
            },
            ["0.4.19"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.19/xlings-0.4.19-windows-x86_64.zip",
                sha256 = "7b1d4be51ea67137d5094eb85661b439b72ed320b13ebc7b36ba679aeb8222d3",
            },
            ["0.4.17"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.17/xlings-0.4.17-windows-x86_64.zip",
                sha256 = "34a2001fbd4a4211e7e658fe70f7476f41b769e8d9f637a8b561c8d93881c0ed",
            },
            ["0.4.16"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.16/xlings-0.4.16-windows-x86_64.zip",
                sha256 = "c57ca9a1ed45f80013f86e4db510a1b565bc146250e02b3a34d6813a93f723b6",
            },
            ["0.4.15"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.15/xlings-0.4.15-windows-x86_64.zip",
                sha256 = "894f2f462fa1d32fb2ca6df5acce460393dfd13b3803d78260cd48886d69dd9a",
            },
            ["0.4.14"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.14/xlings-0.4.14-windows-x86_64.zip",
                sha256 = "92ee06165f7b469ec78a34f5b5b9590d4500cf212e31b24c61f35c653695724a",
            },
            ["0.4.13"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.13/xlings-0.4.13-windows-x86_64.zip",
                sha256 = "6953fc974d241e72de0625d80b15b7250cb071a906a500da5b3c6b410c9df878",
            },
            ["0.4.12"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.12/xlings-0.4.12-windows-x86_64.zip",
                sha256 = "9d600b38a8897e772d6c787df95f9e6e0a13bff3f9c3729bf91ed2f6f66f9e62",
            },
            ["0.4.10"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.10/xlings-0.4.10-windows-x86_64.zip",
                sha256 = "fec7d922d96903b29bfaa59befb241ad87adc059d3f4f3a8dd64fbb46cc532a3",
            },
            ["0.4.8"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.8/xlings-0.4.8-windows-x86_64.zip",
                sha256 = "a1f28b904f79106156de43b5790f7b0338cab1371d2e0ff3eabf7a1636159b2b",
            },
            ["0.4.7"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.7/xlings-0.4.7-windows-x86_64.zip",
                sha256 = "13ecbdac25e5370b97812860aed058e86ac0be6c4a77ebd508a581d2a51172c5",
            },
            ["0.4.6"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.6/xlings-0.4.6-windows-x86_64.zip",
                sha256 = "ed20e4bf2f0b6e4a3c981e87d1c65cec60483350b17e7c5c0f57f1e497aaa8f7",
            },
            ["0.4.5"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.5/xlings-0.4.5-windows-x86_64.zip",
                sha256 = "46a62c229a6b729663e9068782f9ac9ea3b50ad193f8cdb159d90f1c43055d78",
            },
            ["0.4.4"] = {
                url = "https://github.com/openxlings/xlings/releases/download/v0.4.4/xlings-0.4.4-windows-x86_64.zip",
                sha256 = "45a1f6271d23d3386c713340069e8638559520d5bfc5517ef8eb33e1bea2b577",
            },
            ["0.3.1"] = "XLINGS_RES",
            ["0.3.0"] = "XLINGS_RES",
        }
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")

-- A release asset is either the raw ok package (payload root `xlings.okb`) or a platform
-- single-file archive (the historical entries and the transition compatibility assets).
local function is_okb(file)
    return file ~= nil and file:sub(-4) == ".okb"
end

-- The capability probe of xpkg section 6.4: the new libxpkg (0.0.75) exposes `elf.read` as a
-- function; an older client (libxpkg 0.0.69) has a callable-table stub whose `read` is a table.
-- The recipe does not parse client version numbers; the index floor controls retirement later.
local function supports_ok_format()
    local ok, elf = pcall(import, "xim.libxpkg.elf")
    return ok and type(elf) == "table" and type(elf.read) == "function"
end

-- An older client's `xlings` CLI short-circuits shim dispatch (its own name is always the CLI),
-- so the active payload has to carry a native `xlings[.exe]`: its `use` copies that file over
-- <home>/bin/xlings. The raw okb carries the host doors under libexec/xlings/<os>-<arch>/; the
-- old-client branch extracts the host door as that launcher and keeps xlings.okb at the payload
-- root, which the door reads for the active version.
local function install_old_entry(okb)
    local platform = pkginfo.platform()
    local osname = ({ linux = "linux", macosx = "macos", windows = "windows" })[platform]
    local arch = pkginfo.arch()
    local work = path.join(pkginfo.install_dir(), ".okb-unpack")
    os.tryrm(work)
    fs.extract(okb, work)
    local doorname = platform == "windows" and "xlings-door.exe" or "xlings-door"
    local door = path.join(work, "libexec", "xlings", osname .. "-" .. arch, doorname)
    local launcher = path.join(pkginfo.install_dir(), platform == "windows" and "xlings.exe" or "xlings")
    fs.copy(door, launcher, { replace = true })
    fs.chmod(launcher, "+x")
    os.tryrm(work)
end

function install()
    if is_okb(pkginfo.install_file()) then
        local okb = path.join(pkginfo.install_dir(), "xlings.okb")
        os.cp(pkginfo.install_file(), okb, { force = true })
        if not supports_ok_format() then
            install_old_entry(okb)
        end
        return true
    end
    local xlingsdir = pkginfo.install_file()
        :replace(".zip", "")
        :replace(".tar.gz", "")
    os.tryrm(pkginfo.install_dir())
    os.mv(xlingsdir, pkginfo.install_dir())
    return true
end

-- Files the release carries that belong in the HOME, not in the store.
--
-- `install()` moves the whole unpacked tree into the package store, so the
-- payload has `config/themes/*.json` -- but nothing puts them where the client
-- reads them. `ensure_home_layout` does that, and it only runs from
-- `self init` / `self install`: a FRESH install gets the shipped themes and an
-- UPGRADE (`xlings install xlings@latest`, `xlings self update`) does not.
--
-- Measured on 2026-08-22 against a home created by an older xlings, right
-- after 2026.8.22.1 shipped:
--
--     ls $XLINGS_HOME/config/          -> shell            (no themes/)
--     xlings config --theme mono       -> "the configured theme file is not
--                                         there ... using the built-in default"
--
-- So every shipped theme was unreachable for every existing user, while a new
-- one got them -- the two populations disagreeing about what the same version
-- can do.
--
-- Done here rather than in the client because this is a one-shot install
-- action: the recipe owns what an upgrade does, and fixing it here reaches
-- users on their next upgrade instead of waiting for another xlings release.
--
-- The files are xlings-owned (each says "copy me, do not edit in place"), so
-- overwriting is correct; a user's own theme lives at a path they chose.
local function __install_home_config()
    local home = os.getenv("XLINGS_HOME")
    if not home or home == "" then
        home = path.join(os.getenv("HOME") or os.getenv("USERPROFILE") or "", ".xlings")
    end
    if home == ".xlings" then return end   -- no home to resolve; skip quietly

    local src = path.join(pkginfo.install_dir(), "config", "themes")
    if not os.isdir(src) then return end   -- pre-2026.8.22.1 payload

    local dst = path.join(home, "config", "themes")
    os.mkdir(dst)

    -- Named, not globbed. `os.cp` with a wildcard has no other user in this
    -- index, and an unsupported glob in the recipe sandbox does not raise --
    -- it copies nothing and returns, which is indistinguishable from success.
    -- Listing the files means a missing one is a missing file.
    --
    -- A theme added to xlings and not added here ships as "absent", which the
    -- client already reports clearly ("the configured theme file is not
    -- there"); the reverse -- a name here that the payload lacks -- is guarded
    -- by os.isfile below, so an older payload does not error.
    local shipped = { "mono.json", "high-contrast.json" }
    for _, name in ipairs(shipped) do
        local from = path.join(src, name)
        if os.isfile(from) then
            os.cp(from, path.join(dst, name), { force = true })
        end
    end
end

function config()
    local okb = path.join(pkginfo.install_dir(), "xlings.okb")
    if os.isfile(okb) then
        if supports_ok_format() then
            xvm.add("xlings", { file = "xlings.okb", format = "ok" })
        else
            -- The old-client branch's payload root carries the host door as xlings[.exe]; the
            -- old client's `use` copies it over the home entry.
            xvm.add("xlings", {
                bindir = pkginfo.install_dir(),
            })
        end
    elseif supports_ok_format() and os.isfile(path.join(pkginfo.install_dir(), "lib", pkginfo.arch(), "xlings.oke")) then
        -- The payload the install script places (the release's bundle, `xlings self install`): the image in
        -- lib/<arch>/, and in bin/ the entry that starts it. Registered as that install registers it. `self update`
        -- right after it runs this config() over that payload, and registered bin/: the entry then started its own
        -- file under its own name, and in a project every program answered as xlings.
        xvm.add("xlings", { file = "lib/${arch}/xlings.oke", format = "ok" })
        __install_home_config()
    else
        xvm.add("xlings", {
            bindir = path.join(pkginfo.install_dir(), "bin"),
        })
        __install_home_config()
    end
    return true
end

function uninstall()
    xvm.remove("xlings")
    return true
end
