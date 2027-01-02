package = {
    spec = "2",

    homepage = "https://github.com/HuxerUI/HuxerUI",
    name = "huxerui",
    description = "HuxerUI SDK — a modern C++20 cross-platform declarative UI framework "
        .. "(shared state, layout, rendering, native platform backends), with the "
        .. "`huxerui` CLI plus the `hrc` resource compiler and `hcg` code generator.",

    maintainers = {"HuxerUI contributors"},
    licenses = {"MIT"},
    repo = "https://github.com/HuxerUI/HuxerUI",
    docs = "https://github.com/HuxerUI/HuxerUI#readme",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"graphics", "ui", "framework", "library"},
    keywords = {"huxerui", "ui", "declarative", "cpp20", "gtk4", "framework", "sdk"},

    -- The programs every consumer reaches for. `hrc`/`hcg` live under the
    -- platform-tools tree (share/huxerui/tools/<os>/<arch>/), not in bin/, so
    -- each gets an explicit bindir in config().
    programs = {"huxerui", "hrc", "hcg"},
    xvm_enable = true,

    xpm = {
        -- THE TOOLCHAIN AND THE GTK STACK COME FROM XLINGS.
        --
        -- This REPLACES an earlier decision to leave the whole stack on the
        -- host loader, and the reversal is deliberate, so the old argument is
        -- recorded here rather than deleted.
        --
        -- What it said: a UI SDK should bind the desktop the user is actually
        -- logged into, because vendoring GTK4 under an application makes a
        -- second, worse desktop -- its own theme, its own settings daemon, its
        -- own input methods. That is a real cost and it is still real.
        --
        -- Three things outweigh it.
        --
        -- 1. THE PROMISE WAS ALREADY BROKEN. Upstream's README says installing
        --    through xlings "brings the tools the SDK builds with -- CMake,
        --    mcpp and the rest of the toolchain -- so a fresh machine needs
        --    nothing else." This descriptor declared NO deps at all, so a
        --    fresh machine got the SDK and then failed at the first build:
        --        Checking for module 'gtk4>=4.14'
        --          Package 'gtk4', required by 'virtual:world', not found
        --    `huxerui doctor` reported the HOST's cmake. Measured on a box
        --    with no GTK4 development packages.
        --
        -- 2. THE HOST BINDING WAS ALREADY NOT HAPPENING. On any machine that
        --    has `xim:gtk4` installed for any other reason, this SDK's own
        --    DT_NEEDED closure already resolves inside data/xpkgs --
        --    verify-huxerui-closure.sh walks 63 objects and 230 edges and
        --    reports exactly that. The old comment's outcome was therefore
        --    incidental, not enforced. Declaring the deps makes it a
        --    guarantee instead of an accident.
        --
        -- 3. THE OTHER BUILD PATH ALREADY CHOSE THIS. Upstream's own mcpp
        --    manifest pins the same 36-entry closure and says "THE GTK STACK
        --    COMES FROM XLINGS, NOT FROM THE MACHINE". Having the xlings
        --    install disagree with the mcpp build about where GTK comes from
        --    is the confusing state, not a safeguard.
        --
        -- A project that specifically wants host-desktop binding still gets
        -- it: build with the distribution's GTK4 development packages and
        -- CMake outside this payload, which is what cmake/platform/Linux.cmake
        -- has always supported.
        --
        -- The DT_NEEDED closure of bin/huxerui + lib/libhuxerui.so, enumerated
        -- from the 0.4.0 linux-x86_64 artifact with readelf and re-measured at
        -- the bump by verify-huxerui-closure.sh, which walked the installed
        -- payload and resolved every edge inside data/xpkgs:
        --   glibc/gcc-runtime half:  libc.so.6, libm.so.6, libdl.so,
        --                            libstdc++.so.6, libgcc_s.so.1
        --   GTK4 desktop stack:      libgtk-4.so.1, libgdk_pixbuf-2.0.so.0,
        --                            libsoup-3.0.so.0, libgio-2.0.so.0,
        --                            libgobject-2.0.so.0, libglib-2.0.so.0,
        --                            libpango-1.0.so.0, libpangocairo-1.0.so.0,
        --                            libpangoft2-1.0.so.0, libcairo.so.2,
        --                            libgraphene-1.0.so.0, libfontconfig.so.1,
        --                            libepoxy.so.0
        --   (plus libc++_shared.so from the bundled Android runtime payload)
        --
        -- Every soname above now has a package, so the closure is complete.
        linux = {
            -- The build systems the SDK is driven with. The README promises
            -- both come along; without them a fresh machine falls back to the
            -- host's cmake, or has none.
            deps = {
                "xim:cmake",
                "xim:mcpp",

                -- The SDK is C++: bin/huxerui and lib/libhuxerui.so both name
                -- libstdc++.so.6 and libgcc_s.so.1, and neither arrives through
                -- the GTK stack. Measured in a fresh XLINGS_HOME, without this
                -- the closure walk stopped on exactly those two sonames; with
                -- it, all 228 edges resolve inside data/xpkgs.
                "xim:gcc-runtime@>=15",

                -- DIRECT dependencies only. These are exactly the four
                -- modules the SDK's own cmake asks pkg-config for
                -- (HuxerUILinuxStaticDependencies.cmake), with the floors it
                -- states; everything else in the GTK stack arrives through
                -- them, because each xim package declares its own deps.
                --
                -- An earlier revision listed the whole 36-entry closure that
                -- upstream's mcpp.toml pins. Walking the index's own dep graph
                -- from these four reaches 48 packages and covers all 36, so 32
                -- of those entries were restating what gtk4/glib/libsoup
                -- already declare -- and restating a transitive pin is how a
                -- descriptor drifts out of step with the package that owns it.
                --
                -- glib carries a floor because the index offers 2.80.0 as well
                -- as 2.88.3; the other three have a single version each today.
                "xim:gtk4@>=4.14",       -- cmake: gtk4>=4.14
                "xim:libepoxy@>=1.5",    -- cmake: epoxy>=1.5
                "xim:glib@>=2.88",       -- cmake: gio-2.0
                "xim:libsoup@>=3.0",     -- cmake: libsoup-3.0>=3.0
            },
            source = "https://github.com/HuxerUI/HuxerUI/releases/download/v${version}/huxerui-sdk-${version}-linux-${arch}.${ext}",
            ["latest"] = { ref = "0.10.0" },
            -- From 0.9.0 onward, the CN leg is upstream's official CNB release
            -- mirror (the one install.sh and HUXERUI_MIRROR use), not gitcode
            -- xlings-res: all five archives and their .sha256 sidecars are
            -- byte-identical to GitHub. Earlier entries keep the plain GitHub source.
            ["0.10.0"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/HuxerUI/HuxerUI/releases/download/v0.10.0/huxerui-sdk-0.10.0-linux-x86_64.tar.gz",
                        CN     = "https://cnb.cool/HuxerUI/HuxerUI/-/releases/download/v0.10.0/huxerui-sdk-0.10.0-linux-x86_64.tar.gz",
                    },
                    sha256 = "be6eebf50b91c8557a8b17edfb13dd79c87ed4a1132f2a8c424245081e27c625",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/HuxerUI/HuxerUI/releases/download/v0.10.0/huxerui-sdk-0.10.0-linux-aarch64.tar.gz",
                        CN     = "https://cnb.cool/HuxerUI/HuxerUI/-/releases/download/v0.10.0/huxerui-sdk-0.10.0-linux-aarch64.tar.gz",
                    },
                    sha256 = "f7b334571a64a1f8ad8961b6c05eb222ff53aa8e96ee0fa6cea6be8430cd9fa4",
                },
            },
            ["0.9.7"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/HuxerUI/HuxerUI/releases/download/v0.9.7/huxerui-sdk-0.9.7-linux-x86_64.tar.gz",
                        CN     = "https://cnb.cool/HuxerUI/HuxerUI/-/releases/download/v0.9.7/huxerui-sdk-0.9.7-linux-x86_64.tar.gz",
                    },
                    sha256 = "0edd16053915db22cb3318858ddaae95739868dc01856fad5ad91be1adf7b930",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/HuxerUI/HuxerUI/releases/download/v0.9.7/huxerui-sdk-0.9.7-linux-aarch64.tar.gz",
                        CN     = "https://cnb.cool/HuxerUI/HuxerUI/-/releases/download/v0.9.7/huxerui-sdk-0.9.7-linux-aarch64.tar.gz",
                    },
                    sha256 = "936fd12545c27f8c7f3571eeac2b5fdcedb5a70053fe6411b700e316681ae308",
                },
            },
            ["0.9.6"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/HuxerUI/HuxerUI/releases/download/v0.9.6/huxerui-sdk-0.9.6-linux-x86_64.tar.gz",
                        CN     = "https://cnb.cool/HuxerUI/HuxerUI/-/releases/download/v0.9.6/huxerui-sdk-0.9.6-linux-x86_64.tar.gz",
                    },
                    sha256 = "4e0d1fce65c7492829b25dd7c0dd693354e72329067a33a8957274700956a05a",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/HuxerUI/HuxerUI/releases/download/v0.9.6/huxerui-sdk-0.9.6-linux-aarch64.tar.gz",
                        CN     = "https://cnb.cool/HuxerUI/HuxerUI/-/releases/download/v0.9.6/huxerui-sdk-0.9.6-linux-aarch64.tar.gz",
                    },
                    sha256 = "cd3302738db0afada7a1863c87a1bb69aac531807262e2bb909cfb90239ead14",
                },
            },
            ["0.9.5"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/HuxerUI/HuxerUI/releases/download/v0.9.5/huxerui-sdk-0.9.5-linux-x86_64.tar.gz",
                        CN     = "https://cnb.cool/HuxerUI/HuxerUI/-/releases/download/v0.9.5/huxerui-sdk-0.9.5-linux-x86_64.tar.gz",
                    },
                    sha256 = "b138d7040ccfac1e30c58089157b537cf0cfaa81a4db186d8d339be80f6fdb4d",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/HuxerUI/HuxerUI/releases/download/v0.9.5/huxerui-sdk-0.9.5-linux-aarch64.tar.gz",
                        CN     = "https://cnb.cool/HuxerUI/HuxerUI/-/releases/download/v0.9.5/huxerui-sdk-0.9.5-linux-aarch64.tar.gz",
                    },
                    sha256 = "51aa875d51248010a8eda5459d29818f565028a55c55ee56c13c9b4e88cbdad0",
                },
            },
            ["0.9.0"] = {
                revision = 1,
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/HuxerUI/HuxerUI/releases/download/v0.9.0/huxerui-sdk-0.9.0-linux-x86_64.tar.gz",
                        CN     = "https://cnb.cool/HuxerUI/HuxerUI/-/releases/download/v0.9.0/huxerui-sdk-0.9.0-linux-x86_64.tar.gz",
                    },
                    sha256 = "1be2a8def7d4874faddad562f96f5f6fe7560b07aaaef8a741ffd7a4a425cbd2",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/HuxerUI/HuxerUI/releases/download/v0.9.0/huxerui-sdk-0.9.0-linux-aarch64.tar.gz",
                        CN     = "https://cnb.cool/HuxerUI/HuxerUI/-/releases/download/v0.9.0/huxerui-sdk-0.9.0-linux-aarch64.tar.gz",
                    },
                    sha256 = "35540a6d24f1d97527c58bbe2f842ae505330f4508d5e8851456a9998ff1f9ba",
                },
            },
            ["0.8.0"] = {
                sha256 = {
                    x86_64  = "498ff187b05e742dfb24e10e152c734fcd33052f4b8fec0d5e0c7b680631e9c2",
                    aarch64 = "7f657647de7ba9b2064ee1a30b16e28c58e8b0a71227d7d007cb8e3a0cb2831d",
                },
            },
            ["0.7.1"] = {
                sha256 = {
                    x86_64  = "ff0b072f58fba60a87262b38dde1dd54cfb6d2dff41514aa8961b26f82cff9e4",
                    aarch64 = "203e839533d677876546024d7825b0a673206f981552c4c5fc007c7196579ec4",
                },
            },
            ["0.7.0"] = {
                sha256 = {
                    x86_64  = "a3fe31b43048e68402d615be0e9e725f3cc4dc09cd50201e31f28e5939270ec3",
                    aarch64 = "9732b876a8908c5c68e0644a88bc7cc9abb072bc10be4aa0644d3fc3b765628c",
                },
            },
            ["0.6.1"] = {
                sha256 = {
                    x86_64  = "570008e8fad29e28e3f01477313c25327c1b4256224c4c0504ccbbe6fe128e16",
                    aarch64 = "b69cd485df2ac2fd1dfb1514624595c4168f1e4f2a0fd3aaa29bdad6891d7ece",
                },
            },
            ["0.6.0"] = {
                sha256 = {
                    x86_64  = "a494764bff470fa543a52fda0927f8da4863c3a74bf223eea507ecdab089ee11",
                    aarch64 = "25fcf94cf66a6a10bf23b33e60ea0037e234124b1b4657d1e871228bc1d51c62",
                },
            },
            -- 0.5.5 is the first version with a CN mirror: the five release
            -- archives are copied byte for byte to gitcode.com/xlings-res/huxerui
            -- (release tag `0.5.5`, same file names, `.sha256` sidecars beside
            -- them), so every entry names GLOBAL (the upstream release) and CN
            -- explicitly. Earlier versions keep the plain GitHub `source`.
            ["0.5.5"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/HuxerUI/HuxerUI/releases/download/v0.5.5/huxerui-sdk-0.5.5-linux-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/huxerui/releases/download/0.5.5/huxerui-sdk-0.5.5-linux-x86_64.tar.gz",
                    },
                    sha256 = "943606f212f0e476de73f810969b98f52e999bfa0d683482971ac1a9c2de1c1f",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/HuxerUI/HuxerUI/releases/download/v0.5.5/huxerui-sdk-0.5.5-linux-aarch64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/huxerui/releases/download/0.5.5/huxerui-sdk-0.5.5-linux-aarch64.tar.gz",
                    },
                    sha256 = "520c97c28c162f5c3b72626b3d719af9156411daac30909ffe9639f494aea3f5",
                },
            },
            ["0.5.0"] = {
                sha256 = {
                    x86_64  = "25a5b98d5877131e523ff6fd7181dbe07194d22f3538b47e8737ff3310397361",
                    aarch64 = "1a82966a3d824cbaf126606d9e867825e9ee1402e53f17627a77cdcbf28a822d",
                },
            },
            ["0.4.0"] = {
                sha256 = {
                    x86_64  = "86837f3e872fe6716464d1804c10d894957742a6616a8d2977ea93e630799583",
                    aarch64 = "85a6a893015aecf4e548763ea94796c5cf12dd766256639f015d104acb68b658",
                },
            },
            ["0.3.0"] = {
                sha256 = {
                    x86_64  = "5413ccd9d35d0ad50c08c67045d73cb9faff23c04005a554af0faa7a914eb916",
                    aarch64 = "39a6529d14698cd0e168e62a6a7aae482e6914ce409feaa5d5ab524955bd1d41",
                },
            },
            ["0.2.0"] = {
                sha256 = {
                    x86_64  = "f9da279919abc9f6b6a15d0115ce4a859ad9499396c5ee7ba2cb6667187a194a",
                    aarch64 = "17a48d107f8fe9a6467e2c1acd7c7254980bce0fc6420b44998d444261bd18ee",
                },
            },
        },
        macosx = {
            -- The build systems the SDK is driven with. No GTK: the macOS
            -- platform layer binds AppKit/Metal and friends as frameworks,
            -- which the system SDK provides.
            deps = {
                "xim:cmake",
                "xim:mcpp",
            },
            -- xlings spells macOS `macosx`; upstream asset names spell it
            -- `macos`. Platform-scope source override absorbs the difference.
            --
            -- Upstream's mac assets name the ARM build `macos-arm64` (the alias)
            -- while the Linux ones use the canonical `linux-aarch64`, so the
            -- `${arch}` template alone would 404 on Apple Silicon. `arch_alias`
            -- maps the canonical key to upstream's spelling for this platform.
            source = "https://github.com/HuxerUI/HuxerUI/releases/download/v${version}/huxerui-sdk-${version}-macos-${arch_alias}.${ext}",
            ["latest"] = { ref = "0.10.0" },
            -- GLOBAL + CN (upstream CNB mirror, see the linux block). Kept in the
            -- platform template's `${arch_alias}`/`${ext}` form so the entry's
            -- existing resource identity is preserved across the mirror addition.
            ["0.10.0"] = {
                url = {
                    GLOBAL = "https://github.com/HuxerUI/HuxerUI/releases/download/v${version}/huxerui-sdk-${version}-macos-${arch_alias}.${ext}",
                    CN     = "https://cnb.cool/HuxerUI/HuxerUI/-/releases/download/v${version}/huxerui-sdk-${version}-macos-${arch_alias}.${ext}",
                },
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64  = "9380fe19b68fb00b24f75c075dfeb4fd498cafc63074c4eacef0e43afef81dce",
                    aarch64 = "5fe100d8107062a0d1a1e242894e4c239e9bfe683338366813b67fe451877bcd",
                },
            },
            ["0.9.7"] = {
                url = {
                    GLOBAL = "https://github.com/HuxerUI/HuxerUI/releases/download/v${version}/huxerui-sdk-${version}-macos-${arch_alias}.${ext}",
                    CN     = "https://cnb.cool/HuxerUI/HuxerUI/-/releases/download/v${version}/huxerui-sdk-${version}-macos-${arch_alias}.${ext}",
                },
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64  = "f7d45b0f35cdee8e240ee5299c0d31c101091d52013f2f3ac1e2e664a21cc0ca",
                    aarch64 = "b2b44622753ec6dbb45c3fb744ebb0c69a88bb29ac0cf061a078fcef7dbd75ab",
                },
            },
            ["0.9.6"] = {
                url = {
                    GLOBAL = "https://github.com/HuxerUI/HuxerUI/releases/download/v${version}/huxerui-sdk-${version}-macos-${arch_alias}.${ext}",
                    CN     = "https://cnb.cool/HuxerUI/HuxerUI/-/releases/download/v${version}/huxerui-sdk-${version}-macos-${arch_alias}.${ext}",
                },
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64  = "de48e18c5315f4e5f828881fd9c9f103f6e59599fd9044b0679534f09f0a8ecb",
                    aarch64 = "5040646087e3e671e52e19067fb62bdb2e1d7bcbb370e7bfff2362cc4b52ad15",
                },
            },
            ["0.9.5"] = {
                url = {
                    GLOBAL = "https://github.com/HuxerUI/HuxerUI/releases/download/v${version}/huxerui-sdk-${version}-macos-${arch_alias}.${ext}",
                    CN     = "https://cnb.cool/HuxerUI/HuxerUI/-/releases/download/v${version}/huxerui-sdk-${version}-macos-${arch_alias}.${ext}",
                },
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64  = "7a0a6ba05d28a3120fa893014a84a50cdcffccaa9edb9a30f78186fffa37a9ab",
                    aarch64 = "36836a64152879c28b50e7e4c04e5b75ee88586e2a29c3e5b969431924f550ea",
                },
            },
            ["0.9.0"] = {
                revision = 1,
                url = {
                    GLOBAL = "https://github.com/HuxerUI/HuxerUI/releases/download/v${version}/huxerui-sdk-${version}-macos-${arch_alias}.${ext}",
                    CN     = "https://cnb.cool/HuxerUI/HuxerUI/-/releases/download/v${version}/huxerui-sdk-${version}-macos-${arch_alias}.${ext}",
                },
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64  = "e8b900b7ce77d7c07a8c8812f2bce5716e46f56bfd55d1285dc82cb41dede7a3",
                    aarch64 = "0649d4f4e14ff9ce0e0c5be98a6d5d92ba0ba994b6974b14356d37869cd1efb3",
                },
            },
            ["0.8.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64  = "3a77e887e65ac3af7663b40c4e234273170bb66c6165ed56b017184951bbff34",
                    aarch64 = "84ef20eb9cba99c543f512386550b7a1173a585f5538bf03b259b9e8438f74f5",
                },
            },
            ["0.7.1"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64  = "6bdf00d395298f00807d845bafbfd18afd606e31817d13e76ea9a1305ee63b0f",
                    aarch64 = "578c08d8fa92f3036390bb3a477a995634a56bf8866ec5cfe0d7c46afb9d217a",
                },
            },
            ["0.7.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64  = "b397538e8548395d780141ec0cd2fe212ef830242c132421e3778b2f5b9358aa",
                    aarch64 = "6c2c32b3d54641861ad43d1d5e3d4ccd2fc4d57449e9e3be8412761751ed4796",
                },
            },
            ["0.6.1"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64  = "36a88eff55ad595e23e52cd554c58c472ad4b1e37dde9cd53ed6f627b267bac8",
                    aarch64 = "57bf69c80f177649f31b48c90ca0cc6a51be1fbd0a12200a9120b7370d250458",
                },
            },
            ["0.6.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64  = "c1986219c9616fc7a6e9d4f2eebdd39273545c0ba352fb8849a584728f365607",
                    aarch64 = "d015c66297b34357f3b8f16da946be37735e09838ad69dcd3ec5c7b24086a14d",
                },
            },
            -- 0.5.5 names its resources explicitly (GLOBAL + CN mirror, see the
            -- linux block); upstream spells the Apple Silicon archive `macos-arm64`.
            ["0.5.5"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/HuxerUI/HuxerUI/releases/download/v0.5.5/huxerui-sdk-0.5.5-macos-x86_64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/huxerui/releases/download/0.5.5/huxerui-sdk-0.5.5-macos-x86_64.tar.gz",
                    },
                    sha256 = "a409d80cde3abc5195f64159fc6cfd9a843c08b55fb74947a2f75bf8398e9a5c",
                },
                aarch64 = {
                    url = {
                        GLOBAL = "https://github.com/HuxerUI/HuxerUI/releases/download/v0.5.5/huxerui-sdk-0.5.5-macos-arm64.tar.gz",
                        CN     = "https://gitcode.com/xlings-res/huxerui/releases/download/0.5.5/huxerui-sdk-0.5.5-macos-arm64.tar.gz",
                    },
                    sha256 = "b2ef6e7d54742cdc3ff9428120ab1d1acfb418c24c61df8c76f259d260e18704",
                },
            },
            ["0.5.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64  = "fade0e1c027d5844b7a27d7c3d48d94a98b50cd7ad95430dfe4ac552ba0ff05c",
                    aarch64 = "f91183f2488452f2888c438f94d484a0b890e7d9636d4ae0cdfb149cb041183c",
                },
            },
            ["0.4.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64  = "f8052aa997e680dde3677733211d237599404d46479ac1172486ca1c9e186a4d",
                    aarch64 = "fe1f6b8832e39c4434ed4a60f7ae510c12b6ae1ea2968b90f0826cd5a7acb123",
                },
            },
            ["0.3.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64  = "8b29dffe33cdb5b496f17e6c7905725e63f0a17f5e239b6c7c4f9719ea752f95",
                    aarch64 = "87840f81bfc88b595ea1f23b825d9078be9bd609a526ee3e9dac6ff3010a099e",
                },
            },
            ["0.2.0"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64  = "08bcc11c1b3959d2ee9b4a763b81dfef84c6a78414afd5f06409bc0a8ec80b3e",
                    aarch64 = "3c30480e525c10fa8ed3e820e1cbb02b4970860a99167f1d7a63b58697101104",
                },
            },
        },
        windows = {
            -- The build systems the SDK is driven with. No GTK: the Windows
            -- backend is Win32 + Direct2D/DirectWrite, linked against the
            -- Windows SDK.
            deps = {
                "xim:cmake",
                "xim:mcpp",
            },
            -- windows asset is a .zip; ${ext} resolves to `zip` on windows.
            source = "https://github.com/HuxerUI/HuxerUI/releases/download/v${version}/huxerui-sdk-${version}-windows-${arch}.${ext}",
            ["latest"] = { ref = "0.10.0" },
            -- GLOBAL + CN (upstream CNB mirror, see the linux block).
            ["0.10.0"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/HuxerUI/HuxerUI/releases/download/v0.10.0/huxerui-sdk-0.10.0-windows-x86_64.zip",
                        CN     = "https://cnb.cool/HuxerUI/HuxerUI/-/releases/download/v0.10.0/huxerui-sdk-0.10.0-windows-x86_64.zip",
                    },
                    sha256 = "bc98826820ba8912d882ff8c544eba4894b281246fdd4259e02caf08c0f3f7e5",
                },
            },
            ["0.9.7"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/HuxerUI/HuxerUI/releases/download/v0.9.7/huxerui-sdk-0.9.7-windows-x86_64.zip",
                        CN     = "https://cnb.cool/HuxerUI/HuxerUI/-/releases/download/v0.9.7/huxerui-sdk-0.9.7-windows-x86_64.zip",
                    },
                    sha256 = "6620a2dd0ae852ee0f20e906c2b7b51047181a74c084b3b7e1d9c6bba56c5f10",
                },
            },
            ["0.9.6"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/HuxerUI/HuxerUI/releases/download/v0.9.6/huxerui-sdk-0.9.6-windows-x86_64.zip",
                        CN     = "https://cnb.cool/HuxerUI/HuxerUI/-/releases/download/v0.9.6/huxerui-sdk-0.9.6-windows-x86_64.zip",
                    },
                    sha256 = "118190f0120c74bfa5f393bf20c65422590a62b331fdd1fa56a25aa9ba731d75",
                },
            },
            ["0.9.5"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/HuxerUI/HuxerUI/releases/download/v0.9.5/huxerui-sdk-0.9.5-windows-x86_64.zip",
                        CN     = "https://cnb.cool/HuxerUI/HuxerUI/-/releases/download/v0.9.5/huxerui-sdk-0.9.5-windows-x86_64.zip",
                    },
                    sha256 = "658f96f46666f58783d1ebb203371d0bedd2b9391cae429fdfd88e456adac532",
                },
            },
            ["0.9.0"] = {
                revision = 1,
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/HuxerUI/HuxerUI/releases/download/v0.9.0/huxerui-sdk-0.9.0-windows-x86_64.zip",
                        CN     = "https://cnb.cool/HuxerUI/HuxerUI/-/releases/download/v0.9.0/huxerui-sdk-0.9.0-windows-x86_64.zip",
                    },
                    sha256 = "1f3d39a2352612d6adafda75d7c4af7eb3cfcaa3a7867ef48c38543ecd2ddfc1",
                },
            },
            ["0.8.0"] = {
                sha256 = {
                    x86_64 = "0ad96b22f3f6b10c1c1b16cb9f70d82dabf5454e53e20eec53616756f3cafa43",
                },
            },
            ["0.7.1"] = {
                sha256 = {
                    x86_64 = "c9eceb4fd788d9b1be729005267c3ecfef81dd094b138b8773a1ef24cf00afc5",
                },
            },
            ["0.7.0"] = {
                sha256 = {
                    x86_64 = "6c54a6ee8b15a2b5c7bd5a355599f1bb20470f0daf4e70859400d6b9b0148034",
                },
            },
            ["0.6.1"] = {
                sha256 = {
                    x86_64 = "19f4d302d0b8b50122f9f6877f12205c9def6847eb3dcf826b83678d920b05fd",
                },
            },
            ["0.6.0"] = {
                sha256 = {
                    x86_64 = "77aa53c0a576c9298880ee2590434bc5347a5a5405c261805da617df5f68b6b4",
                },
            },
            ["0.5.5"] = {
                x86_64 = {
                    url = {
                        GLOBAL = "https://github.com/HuxerUI/HuxerUI/releases/download/v0.5.5/huxerui-sdk-0.5.5-windows-x86_64.zip",
                        CN     = "https://gitcode.com/xlings-res/huxerui/releases/download/0.5.5/huxerui-sdk-0.5.5-windows-x86_64.zip",
                    },
                    sha256 = "ca6b27fc6b47db5ff14ed50f7a15c563d9b8a1587e1ffadbab7fe951684927bb",
                },
            },
            ["0.5.0"] = {
                sha256 = {
                    x86_64 = "70b58c4c6bfa17c34c3e36a21c2ac47f509a7d5a33e7319c41b5f06fa91cdf76",
                },
            },
            ["0.4.0"] = {
                sha256 = {
                    x86_64 = "5eb4deaf2bdbccf9be8f198e915c2eb176f2287088c169adb687baf40fd69fee",
                },
            },
            ["0.3.0"] = {
                sha256 = {
                    x86_64 = "d1aca11de979070f950f16d319492d3f9fc0355d1ddbcb9bb926d79872bc2ef4",
                },
            },
            ["0.2.0"] = {
                sha256 = {
                    x86_64 = "0793cd8d74ed2959ccec20af6fb5800959b9090113712e97781dbc78db9c9143",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.log")
import("xim.libxpkg.subos")

-- The upstream archives wrap the payload in a single
-- `huxerui-sdk-<version>-<os>-<arch>/` directory. Locate it by content rather
-- than by reconstructing the name, so a flat re-pack or a stray sibling does
-- not silently install the wrong tree.
local function payload_root()
    local file = pkginfo.install_file() or ""
    local base = path.directory(file)

    -- Wrapped shape: <base>/huxerui-sdk-<ver>-<os>-<arch>/
    local stem = (file:match("[^/\\]+$") or "")
        :gsub("%.tar%.gz$", "")
        :gsub("%.zip$", "")
    if stem ~= "" and os.isdir(path.join(base, stem)) then
        return path.join(base, stem)
    end

    -- Fallback: scan siblings for the one directory that is an SDK root.
    for _, d in ipairs(os.dirs(path.join(base, "*"))) do
        if os.isfile(path.join(d, "include", "huxerui", "huxerui.h"))
           and os.isfile(path.join(d, "lib", "cmake", "HuxerUI", "HuxerUIConfig.cmake")) then
            return d
        end
    end

    error("cannot locate the HuxerUI SDK payload under '" .. tostring(base) .. "'")
end

-- True when this payload is the Windows build (zip, .exe, no ELF).
local function is_windows_payload(dir)
    return os.isfile(path.join(dir, "bin", "huxerui.exe"))
end

-- The platform-tools directory that holds hrc / hcg for THIS payload.
-- share/huxerui/tools/<os>/<arch>/{hrc,hcg}
local function tools_bindir(dir)
    for _, osname in ipairs({"windows", "linux", "macos"}) do
        local osd = path.join(dir, "share", "huxerui", "tools", osname)
        if os.isdir(osd) then
            for _, ad in ipairs(os.dirs(path.join(osd, "*"))) do
                if os.isfile(path.join(ad, "hrc"))
                   or os.isfile(path.join(ad, "hrc.exe")) then
                    return ad
                end
            end
        end
    end
    return nil
end

function install()
    local src = payload_root()
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    os.mv(src, dir)

    -- Assert the four artifacts upstream's own `is_sdk` check requires, so a
    -- truncated download fails here with a named file instead of later as a
    -- cmake "cannot locate HUXERUI_HOME".
    local exe = is_windows_payload(dir) and "huxerui.exe" or "huxerui"
    local required = {
        path.join("bin", exe),
        path.join("include", "huxerui", "huxerui.h"),
        path.join("lib", "cmake", "HuxerUI", "HuxerUIConfig.cmake"),
        path.join("share", "huxerui", "resources", "huxerui", "resources.bin"),
    }
    local missing = {}
    for _, rel in ipairs(required) do
        if not os.isfile(path.join(dir, rel)) then
            table.insert(missing, rel)
        end
    end
    if #missing > 0 then
        error("huxerui payload is incomplete; missing:\n    "
              .. table.concat(missing, "\n    "))
    end
    return true
end

function config()
    local idir = pkginfo.install_dir()
    local binding = package.name .. "@" .. pkginfo.version()

    -- PKG_CONFIG_PATH RIDES THE SHIM, not the subos.
    --
    -- The deps above install the GTK stack, and each of those packages calls
    -- `sysroot.declare_pkgconfig`, which aggregates every payload's .pc into
    -- ONE directory: <subos>/usr/lib/pkgconfig. Nothing points pkg-config at
    -- it, though -- a subos does not remap `/`, so the plain
    -- /usr/bin/pkg-config inside one searches the HOST's default pc_path and
    -- finds none of it. Verified: `xlings subos use default --cmd
    -- 'pkg-config --modversion gtk4'` fails, with and without --sandbox.
    --
    -- `subos.env` would fix it only inside `xlings subos use` (mesa.lua says
    -- so), and the documented workflow is `huxerui build linux` from an
    -- ordinary shell. A per-shim env DOES reach that: cmake is a CHILD of this
    -- shim and inherits it. This is the msvc.lua shape, which feeds INCLUDE
    -- and LIB to cl the same way -- and the reason HUXERUI_HOME below is NOT
    -- done this way still holds, because a consumer may run cmake directly,
    -- without the shim.
    --
    -- `${XLINGS_DYNAMIC_SUBOS_DIR}`, NOT `system.subos_sysrootdir()`. The
    -- spec requires a placeholder ("a literal absolute path pins the manifest
    -- to the machine that wrote it"), and this one is resolved by the shim at
    -- DISPATCH time rather than at install time -- graphics.lua states the
    -- rule and `graphics.consumer_envs()` is the same construction. It matters
    -- here because the xvm record is keyed by program and version with NO
    -- subos dimension: baking the active subos's path at install time would
    -- have handed every OTHER subos on the machine the wrong pkgconfig
    -- directory, and silently.
    --
    -- xvm PREPENDS rather than overwrites -- measured, with a caller value:
    --     PKG_CONFIG_PATH=/tmp/caller-marker huxerui build linux
    --     -- PCP_SEEN=[<subos>/usr/lib/pkgconfig:/tmp/caller-marker]
    -- so a consumer pointing at their own .pc keeps it, and a host GTK4 dev
    -- install still wins nothing it did not already win.
    --
    -- Set on every platform: it is one path, harmless where nothing reads it.

    -- `package.name` IS one of the programs ("huxerui"), so there is no
    -- separate binding root to register -- the program node is the root, the
    -- same shape slang.lua uses. Registering both `xvm.add("huxerui")` and a
    -- bare root of the same name trips xvm-duplicate-registration.
    xvm.add("huxerui", {
        bindir = path.join(idir, "bin"),
        envs   = { PKG_CONFIG_PATH = "${XLINGS_DYNAMIC_SUBOS_DIR}/usr/lib/pkgconfig" },
    })

    local tdir = tools_bindir(idir)
    if tdir then
        xvm.add("hrc", { bindir = tdir })
        xvm.add("hcg", { bindir = tdir })
    else
        log.warn("no platform-tools dir (hrc/hcg) found under share/huxerui/tools; "
                 .. "registering only the huxerui CLI")
    end

    -- HUXERUI_HOME is read by the consumer's BUILD system (cmake's
    -- `add_subdirectory("${HUXERUI_HOME}" ...)`, gradle, xcode), not by the
    -- `huxerui` shim alone, so a per-shim env cannot reach it. It belongs in
    -- the subos, exactly like msvc's VSINSTALLDIR. Probe with type(): import()
    -- answers an unknown module member with a truthy stub.
    if type(subos.env) == "function" then
        subos.env{ var = "HUXERUI_HOME", op = "set", value = "${pkgdir}", binding = binding }
    end
    return true
end

function uninstall()
    xvm.remove("hrc")
    xvm.remove("hcg")
    xvm.remove("huxerui")
    -- HUXERUI_HOME is provider-scoped via subos.env; no manual cleanup here.
    return true
end
