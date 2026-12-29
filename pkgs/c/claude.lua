-- Claude Code CLI — Anthropic's official *native* single-file executable.
--
-- Until 2.1.220 this recipe installed the npm package
-- `@anthropic-ai/claude-code` and therefore dragged node + npm in as
-- dependencies, ran a postinstall that downloaded the real binary a
-- second time, and needed a runtime probe to tell the two historical
-- layouts (`cli.js` vs `bin/claude.exe`) apart. Anthropic now publishes
-- the platform binary directly — it is what
-- `curl -fsSL https://claude.ai/install.sh | bash` fetches — so all of
-- that is gone: one download, one file, chmod +x.
--
-- URL shape, read off the official installers (claude.ai/install.sh and
-- claude.ai/install.ps1):
--
--   https://downloads.claude.ai/claude-code-releases/<version>/<platform>/claude      (unix)
--   https://downloads.claude.ai/claude-code-releases/<version>/<platform>/claude.exe  (windows)
--   platform = {linux,darwin,win32}-{x64,arm64}  (+ linux-*-musl variants)
--
--   https://downloads.claude.ai/claude-code-releases/<version>/manifest.json
--     carries the authoritative per-platform sha256. Every hash below was
--     taken from there; the ones for the mirrored versions (2.1.222,
--     2.1.258, 2.1.281, 2.1.317, 2.1.322, 2.1.332, 2.1.354, 2.1.358)
--     were re-verified against the downloaded bytes before the CN mirror
--     was published.
--
--   https://downloads.claude.ai/claude-code-releases/latest  -> "2.1.358"
--   https://downloads.claude.ai/claude-code-releases/stable  -> "2.1.352"
--
-- Linux deliberately uses the **glibc** asset, not `linux-x64-musl`: the
-- musl one is not static, it is dynamically linked against
-- /lib/ld-musl-x86_64.so.1, which a glibc host does not have. The glibc
-- build only needs NEEDED libc/libm/libdl/librt/libpthread and its
-- highest referenced symbol version is GLIBC_2.17 (readelf -V), i.e.
-- every mainstream distro since 2012.
--
-- `xim:musl` now exists, so the obvious next thought is to ship the musl
-- asset against it and stop depending on the host libc at all. It really
-- does work — `<musl>/lib/ld-musl-x86_64.so.1 claude --version` prints
-- 2.1.222, and --help / doctor / `mcp list` all run — but only by
-- invoking the loader explicitly, and that is not free:
--
--   $ claude doctor                            → Running: native
--   $ /lib64/ld-linux-x86-64.so.2 claude doctor → Running: package-manager
--
-- Same binary, different answer. Under explicit-loader invocation the
-- kernel points /proc/self/exe at the LOADER, not the program (measured:
-- it reads back as `.../lib/libc.so`), and this binary contains three
-- references to /proc/self/exe — it is how Bun computes
-- `process.execPath`. Everything that re-spawns the CLI from that path
-- would exec libc.so. `--version` passing proves nothing about it. So
-- the glibc asset stays, and the host loader with it.
--
-- `deps` is deliberately EMPTY on linux, and that is load-bearing.
-- Declaring `xim:glibc@...` would hand xlings' predicate-driven elfpatch
-- a loader provider to key off, and **patchelf destroys this binary**:
-- it is a Bun single-file executable whose JS payload is appended after
-- the ELF image, so rewriting the section table grows the file
-- (289,467,400 -> 289,475,592 bytes on 2.1.222 linux-x64) and the
-- payload can no longer be found — `claude --version` then dies with
-- SIGSEGV. Verified 2026-08-06. With no dep the predicate never fires,
-- the binary keeps its own absolute INTERP
-- (/lib64/ld-linux-x86-64.so.2) and runs against the host glibc, which
-- is exactly what the official installer produces too. Compare
-- aarch64-linux-musl-gcc.lua's "no deps" note — same conclusion from the
-- other side: there the payload needs no patching because it is static,
-- here it must not be patched at all.
--
-- Adding `xim:musl` to `deps` would not change this: elfpatch IS
-- patchelf, so pointing the dep at a musl loader instead of a glibc one
-- reaches the same SIGSEGV by the same route. The only patch-free way to
-- redirect the loader is the explicit invocation above, and it costs
-- `process.execPath`.
--
-- GLOBAL = downloads.claude.ai, the authoritative upstream.
-- CN     = gitcode.com/xlings-res/claude, a byte-identical copy of the
--          same bytes (asset renamed to claude-<version>-<platform> so
--          all six platform binaries can live in one release), published
--          so mainland-China installs don't have to reach
--          downloads.claude.ai. Only the version `latest` points at gets a
--          new mirror — each asset is ~318-351 MB, and older pins are rare
--          enough not to be worth ~2 GB of mirror per release. Previously
--          mirrored versions keep their CN entry (the assets stay up), so
--          2.1.222, 2.1.258, 2.1.281, 2.1.317, 2.1.322, 2.1.332 and 2.1.354
--          still resolve through the mirror too.

local _CC_GLOBAL = "https://downloads.claude.ai/claude-code-releases"
local _CC_CN = "https://gitcode.com/xlings-res/claude/releases/download"

local function _asset(platform)
    return platform:find("^win32") and "claude.exe" or "claude"
end

-- Upstream only. Used for the historical pins, which are not mirrored.
local function _up(ver, platform, sha256)
    return {
        url = string.format("%s/%s/%s/%s", _CC_GLOBAL, ver, platform, _asset(platform)),
        sha256 = sha256,
    }
end

-- Upstream + the CN mirror of the same bytes.
local function _mirrored(ver, platform, sha256)
    local suffix = platform:find("^win32") and ".exe" or ""
    return {
        url = {
            GLOBAL = string.format("%s/%s/%s/%s", _CC_GLOBAL, ver, platform, _asset(platform)),
            CN = string.format("%s/%s/claude-%s-%s%s", _CC_CN, ver, ver, platform, suffix),
        },
        sha256 = sha256,
    }
end

-- One platform's per-arch resource map (Shape B). `mirrored` opts the
-- version into the CN table; without it the entry stays upstream-only.
local function _entry(prefix, ver, sha_x86_64, sha_aarch64, mirrored)
    local res = mirrored and _mirrored or _up
    return {
        x86_64 = res(ver, prefix .. "-x64", sha_x86_64),
        aarch64 = res(ver, prefix .. "-arm64", sha_aarch64),
    }
end

local function _linux(ver, sha_x86_64, sha_aarch64, mirrored)
    return _entry("linux", ver, sha_x86_64, sha_aarch64, mirrored)
end

local function _macosx(ver, sha_x86_64, sha_aarch64, mirrored)
    return _entry("darwin", ver, sha_x86_64, sha_aarch64, mirrored)
end

local function _windows(ver, sha_x86_64, sha_aarch64, mirrored)
    return _entry("win32", ver, sha_x86_64, sha_aarch64, mirrored)
end

package = {
    spec = "2",

    name = "claude",
    description = "Claude Code CLI from Anthropic",
    homepage = "https://github.com/anthropics/claude-code",
    licenses = {"MIT"},
    repo = "https://github.com/anthropics/claude-code",
    docs = "https://docs.anthropic.com/en/docs/claude-code/overview",

    -- No `package.ci`: the version pointer lives at
    -- downloads.claude.ai/claude-code-releases/latest, not in a git tag,
    -- and version-check.py only knows how to read release tags. Bumps
    -- are done by hand, together with the CN mirror push.

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"ai", "cli", "tools"},
    keywords = {"claude", "anthropic", "agent", "cli"},

    programs = {"claude"},
    xvm_enable = true,

    xpm = {
        linux = {
            ["latest"] = { ref = "2.1.358" },
            ["2.1.358"] = _linux("2.1.358",
                "b4867406bbf4053e627d466a46dde08b509962e4f0cd240deefc08ed440617d5",
                "8e28298e689f84b8fbe66f09ecf9acade601a50383a2bf4631bb33dd1c21c401", true),
            ["2.1.354"] = _linux("2.1.354",
                "90de4f327e39b750d9592f5c5254b398f43b5dbc6faa91dc688b7006966ed7e5",
                "55193c39ec51dd1c4629b69717761f1ce4ff2fa1f119f8d9d99e5a23c27546ef", true),
            -- 2.1.352 is upstream's `stable` channel head; kept as a pin
            -- for anyone who wants the slower-moving line.
            ["2.1.352"] = _linux("2.1.352",
                "8bc94a846d365351c589c3e249b3c15de0f4fa7b17e32b903ad137d9cfdfa2fa",
                "c8cb45c2b0d99c8ff8c8d5c82bee3164a367da500de74635afb656278edf8588"),
            ["2.1.332"] = _linux("2.1.332",
                "a2df1f41bb00250992926420d0063f89b127cb81abdd284dbefb80c50ff1d026",
                "50c305fcb8912851ce774429131d94ed6f84edbe3d8d0ed7a59dade5d893acc0", true),
            ["2.1.322"] = _linux("2.1.322",
                "bfb3703ad5380242328459bc62ada4bde8ae7ba57c6e1eeadb9c00e08874c478",
                "f220ca50ea4f3222043ff83cc224a1262e0196e9897acc0871efa94235b0c1fd", true),
            ["2.1.317"] = _linux("2.1.317",
                "eb224419e344575faa4a1f39b290b649425a10cd5ee2ef1d003480cd9ae57eb0",
                "563a0d60ad0c223d9415768210997acb0f7134ea51dc3c238e88bc2e18ddeefa", true),
            -- `stable`'s head back when 2.1.317 was the latest pin.
            ["2.1.311"] = _linux("2.1.311",
                "86dc1fcc69498159eaf15f446613e847010f9036bfbbdffd4c49350be8489ada",
                "2e2496c9a8065df93acb0fca2d341f59a6b8777649b2e025ab8c9bcd5eef61f3"),
            ["2.1.281"] = _linux("2.1.281",
                "56fe3da88458465fb27d7e9299dddb3fead55750fb9c2de795f233b5eea6dce1",
                "dd27b36438a4fed1670cd29bad2fda6a73b628b6da55443e5c2f647fe6ed328f", true),
            -- `stable`'s head back when 2.1.281 was the latest pin.
            ["2.1.273"] = _linux("2.1.273",
                "6c752e2cc7c110c9df15f26d8d134d438c5ae95dbd610efc1a308bf7f9c5f6c1",
                "103cfab4d6ae898b6af692336fb662ffcc607075cc6408892bd350b3f549ebee"),
            ["2.1.258"] = _linux("2.1.258",
                "704f1334ac65d3e89e1c6c1d7663293ad786a6166afdb71b5075337df630f976",
                "43dc490af55262edcb3e9b1cb315de22cc09ccb08bd52a4c39bc5eabaa63100f", true),
            -- `stable`'s head back when 2.1.258 was the latest pin.
            ["2.1.236"] = _linux("2.1.236",
                "6c8818fa22187aa555c242be4abbacc44d6b71a32ac9631ee7b2b5d12f51f752",
                "c38d37deaf1643083326c48a6acc0afb09dada126e6bda77ef1a4410ae60ca12"),
            ["2.1.222"] = _linux("2.1.222",
                "10caae8f22b915c26bfff0e013a4d45608c4f1ae287583626569156f447730e5",
                "a04be0a8d7fe0259571ab7411d51d85658d71a4a26ce62b60c908290372e6016", true),
            -- `stable`'s head back when 2.1.222 was the latest pin.
            ["2.1.220"] = _linux("2.1.220",
                "674f61f20ff306f3100cf9200e4c36c4b70278b5bef2884549819b942a89c863",
                "159e4a51d796f3bf14677577100f7efb845611b1ceaf0c30cbd8d4650d942185"),
            ["2.1.218"] = _linux("2.1.218",
                "e12071751a9336b8af1012c103358ff04ac18f9aaff4a738cff7ba5cdfaf63f2",
                "295fd30481bd03b38450fdec2a6e25bb6472c2074f04b0c4a566cd5988f230bf"),
            ["2.1.198"] = _linux("2.1.198",
                "7066af42a5fe93038c13af5072d4c034dc3928092cb121fdd892c76b94b6b84d",
                "99b50a6f2b1f3ef07bcaf1e58a2f9883c470c84e428afa321972b1aa20372e9a"),
            ["2.1.156"] = _linux("2.1.156",
                "6d83cd2264450c5e54fc988be1032c288cf418ee604294acfb8fc4ac28f5f7a3",
                "7ed95d0a93aeb40e2b98e234b760d9295b7044ef678c62db8d1f5e14bfd57878"),
            ["2.1.153"] = _linux("2.1.153",
                "214f603f31942162dac9a65f18d43b3ac646ae215240fad481c4aad6c60f2e38",
                "6277fbbea72228a069e4719fc3e5fa36f16749247a2321c520dae93e83e92d9c"),
            ["2.1.142"] = _linux("2.1.142",
                "1249a1dadfe2d48f320bd4e1b657a1a0d82435da76deb11ce509822407cf24ec",
                "767b13fc28763ca9d663b00f90e501f134b356f1b72dcf0eea59b7e3bed86411"),
            ["2.1.90"] = _linux("2.1.90",
                "6074e3959989b2958a9abec60adf7b441a0f6f1c7e66401abff0fe54dad04fd6",
                "15d5089ee7d9981faacf5463eabd427a012814d9fc02113883bb23a4f387ad4a"),
            ["2.1.63"] = _linux("2.1.63",
                "734447e461bb92f0ffd5f683bb6216c35a3c16e8dd84be8d150b43605d39b0d1",
                "1fec8c8369606b4a6c00af963354b7d48aee793ed5db378fe4cf280149f3190a"),
        },
        macosx = {
            ["latest"] = { ref = "2.1.358" },
            ["2.1.358"] = _macosx("2.1.358",
                "eecc86ad5372e942031159798bd6a37d2652a57fc750fabde95469ee72310870",
                "82c0947e258f28cc8531d6d37fb367f06f2731c9bc06368a54038250c34b8d89", true),
            ["2.1.354"] = _macosx("2.1.354",
                "671920b2761e3bb95c2c2392d7500e1452d49662102b76c9e1125dbd00adf479",
                "249230c523fc20284f09e5f944511769cc4662a0e5799b37dbe545bd8d887618", true),
            ["2.1.352"] = _macosx("2.1.352",
                "172c1ec0299008064dc4247800cdfa93099a24d820832b159ca30295f8e4bdc0",
                "366bea1a9845844a54b928f99fb746a1c1924c3eaceac684b9f601e7a65d5148"),
            ["2.1.332"] = _macosx("2.1.332",
                "3ceb285194091d45b150561ac5d58ab5a58cddcdc6d086f883039a652c037cfa",
                "5b8214f8f082f3187420b27b4063b9b4f4d9412cd66ea436d6d1966ad582700f", true),
            ["2.1.322"] = _macosx("2.1.322",
                "b513d15117cbf1bb05095dab41963fd394ff40de1fa99dcc6d7d1033bf292e9b",
                "a9d237949db816a0b7afd88a9a8e1df36b3a597a30f5a41d1c0539eb180a3450", true),
            ["2.1.317"] = _macosx("2.1.317",
                "01c714bc7febdb008f28e3f6facb1dc37e46a4d8fa8db58df2e281ee51cb333c",
                "09f153b46b5df9e8b3454716d682a91901de020cbca630f61dec1a015b32b5e9", true),
            ["2.1.311"] = _macosx("2.1.311",
                "d34e1cb82015b050471a97574aa6ea6f698ecf3a97a61c980961f43ad9f838f5",
                "85d8c08707fcfd1e78ffa0204eefbc6ec9e4fe22f375fb2767ef85d957ed3161"),
            ["2.1.281"] = _macosx("2.1.281",
                "a9355cbb0d291ce948efcf61a6ef397401672f64fa5e5e67bca092fed6cd9088",
                "a922981f6f3b55a251ef9f9dbaa0621a5f99cbcb5ca67f8a797476ccfc83f626", true),
            ["2.1.273"] = _macosx("2.1.273",
                "2030ecf911e301e778b3c5a49068d6751384c830e48ea14f11eb61dd23622cee",
                "953e9880dbcb0b70f31c1f508de6a3fd389753d131688557fd992da9184693fb"),
            ["2.1.258"] = _macosx("2.1.258",
                "c857db5cd712865623bd61e806cf3f7e8e279c9e5c7c0af5eca06ca6717fc7fb",
                "b63136194160791c27cfa7b0403060d85eb0752991625fde8c09f9acacb17c78", true),
            ["2.1.236"] = _macosx("2.1.236",
                "3ce6a8e016fcae45ad3f2dc78f1980600d3908c302355396a0d6bc17b5d43333",
                "6bc4ba992d2786cbf0237c4453ca53c1fdf0c3b3d83ffa0025c0d8190ed27848"),
            ["2.1.222"] = _macosx("2.1.222",
                "36bfc6482a25730dbb1cee72589e522c66c45a4dc9ebfdd8a76a8113b01b6188",
                "c66a6cc6fa2e8145bb1a6e77831f2caf4b83690ff04650500dfa6e2c05ca997c", true),
            ["2.1.220"] = _macosx("2.1.220",
                "dca7be0aa7d3d924836d440e0c6d8e3d47ef3c8e61fa5809b54b9017170ce2f3",
                "8addc857f3fe64d5a0368af9ee50321b50afb4a6918ba3ef018ab84f5dbbe081"),
            ["2.1.218"] = _macosx("2.1.218",
                "9862b74a083e8a4ed572f99cbd4895185e0dd5a0a601affb0fb8e43d8d1f40e6",
                "71abaff59312c9a9b6a1d818365048b42e4e95cc521a823660eded3e0880d9b7"),
            ["2.1.198"] = _macosx("2.1.198",
                "280b6cfc60dacc4caed31af1249e53c259c01759556e60633944c02405c82dd0",
                "ab6f7ee109816ede414f7c285446633f805b623aa609f425609a64266451d61e"),
            ["2.1.156"] = _macosx("2.1.156",
                "ccd608c694677324e24dec7d1253b51f887a7be838cdb75b22d5362c97351107",
                "9c1e8601031f5cbb3101e49dda22bf8ba31183692c705e267a6923585fa2ba09"),
            ["2.1.153"] = _macosx("2.1.153",
                "4b90521c64b728caabe221737ce8a83d362ef0852eee7d789f014f7ff73ce97b",
                "449d9c89d7a63b1d427d912a7bd6e6f23f9a7b363866697c9fa9a0012546b254"),
            ["2.1.142"] = _macosx("2.1.142",
                "d00bc6fb38d0837ce811cc862a3b6822795b33dbce8361703b1e5e903bd240fd",
                "772021afa051160b97e04d379738df84d4cacd311e8c199a325fb013b3eaa448"),
            ["2.1.90"] = _macosx("2.1.90",
                "9934675063ea4360665b7a43f649c92e6ba5cf93257324af7af1a6b490746395",
                "73c1a7570501ca743cd2d7467cb4699103534a2138052a4e6cab53c0e09d79c8"),
            ["2.1.63"] = _macosx("2.1.63",
                "07842d6521f59bc68979d833ef33cbc1b985b9f5e09fa8975efe039989666aa9",
                "2e8667322e0bd104087df2a8857f176acc75d7091aa02828825dfeb4a5708531"),
        },
        windows = {
            ["latest"] = { ref = "2.1.358" },
            ["2.1.358"] = _windows("2.1.358",
                "3aa9da6362ba934b2fd096415918aab8281aa8c9d0fd03341477de9fbfaf5454",
                "bc9602da2682680a21fdd6452c4abf99551d1cb2b119401a739c87b6fb370c1e", true),
            ["2.1.354"] = _windows("2.1.354",
                "93abcc68fac0d2ae8fd38ad83a4e87318b899e441faf9ab1403632f380bd874f",
                "1c114c837ef64aad71ed479f94650ae7779a4310d3d9a3386948507ed550e6e3", true),
            ["2.1.352"] = _windows("2.1.352",
                "4302cbd6697cfa9e0d91c268092968c0b1b0b4e4a3865000d87e0d8c8381a7e7",
                "5ef1ffd5b1f2db85d5e26724dfc2e931635e8c28be4782b21c3279ffe89f5a14"),
            ["2.1.332"] = _windows("2.1.332",
                "e6652f9170a07df45f1db3e0520f1df0f7b385181ff74f70f49398a67b5fd320",
                "3e5f5a60279364592f2be7b35a7812f8474e5c8ac809203ceb0a4b12bcd02f32", true),
            ["2.1.322"] = _windows("2.1.322",
                "345996b4bdbae21d817f750fae2f34cbf8d81224a5444c78136091d121beb298",
                "8e32c3f2fee1e5c17f0ae9a544fedf0951c4d0482268bb47c06c229fc62894c4", true),
            ["2.1.317"] = _windows("2.1.317",
                "26b01ec22df2c17ac7f5703aa547d36706e8d58412136ced0344a8ced4d86038",
                "085bb0c34803276156b44dc529a0ad55bf74e2d2c5baaade620194b72cb27f16", true),
            ["2.1.311"] = _windows("2.1.311",
                "966f4b2ce962298f5dee6a942e8c47c8f97392e69e728e622319a98b259c0680",
                "951b5d94bf2a5296db2c442784e68d18fa04dec2d7d2e805aa50e75d618aad5e"),
            ["2.1.281"] = _windows("2.1.281",
                "39be063c2512b43347fe7b0ab18c46f1596141701c9c5fc895ddfca9a051067c",
                "103730182fe4dd36b8ff7791a408ac6144b2c40e35ab7b56b3561ce1d385ecbb", true),
            ["2.1.273"] = _windows("2.1.273",
                "19654006672b6da7c945115eea99ca10051796016df563a65b3f0c7d72720ef0",
                "1257608d7a34515d98c23a6884fbe658195f2de430ae1679f047f4d8afda20d6"),
            ["2.1.258"] = _windows("2.1.258",
                "22f5f3a44093e14c75a4d1c8ce25c730b21dd634318fbe3268e9057d12b17c41",
                "42675c431b6014ad7243fea0ed0e371045dedc89d94aac81a9a0f528e644ed97", true),
            ["2.1.236"] = _windows("2.1.236",
                "647e736f20c9ff0553c754624cbf8a6dcac196e8595509d8f63dce8bbe818757",
                "95726b1cb3bd6541a695e4d3ee00716b4e1e5157cdef0a3cbce614d5cc140e9d"),
            ["2.1.222"] = _windows("2.1.222",
                "032cb799d2abfaa6ca440f6458304b9a2a250521063d21ebcea7f3c77c443db7",
                "f760aa2782019e55b1e44fda9eddec85ca8499429da87efddd47ab18d4a716a2", true),
            ["2.1.220"] = _windows("2.1.220",
                "af5bf1f1b2aadffc768eccd787084c6fdf9ba81624cbe96c1c6d9ac1a1550231",
                "07343ace8a2e9ba87eed716e9c0261ce4bda8954c316695e4cb26fd0605de13c"),
            ["2.1.218"] = _windows("2.1.218",
                "81fcf59bb7abb558aedc6f2361f4723b3d757d28e799962d88b18b4520df66ca",
                "a7959fd87feb9557d56f4e5752f7ed1ddf405f3bea91b2571bf93af636efd193"),
            ["2.1.198"] = _windows("2.1.198",
                "6afd07cb03aa981c5e918808f53a1e2b729015b695122a944f6e41aaf5393933",
                "10a6d21332f674c87f52b1dc09926945d0169f1bb82aced84ada100639ab70bc"),
            ["2.1.156"] = _windows("2.1.156",
                "188cc105e1caaed88f63ac2060283eb426ea17a69130810c10126b2c14f7dc7e",
                "1e10b4fa9e8a4829cfdf77a9c55cfe0dd26c54f2afb4d3dd9d19ff9e99ca1887"),
            ["2.1.153"] = _windows("2.1.153",
                "8bda00dba0e8b44e67966a07ee32cf23032f7ebb90e77d4f82ab2e39b1118623",
                "240240e32f10bc7d4124c1c5603313e243cabaae80e174e2c6eb27f5b1e1ebe9"),
            ["2.1.142"] = _windows("2.1.142",
                "0778b1c607ee3282ba8ea3f0c684edb05f597454cc0d21386a84576b5434b1c7",
                "95a966b0729f9f7c28c68df3d63e7f5ac6ac72abab209392800e9a40292f3bfc"),
            ["2.1.90"] = _windows("2.1.90",
                "f6be38fbdcadc373e93f751d1286845f58b032690e32be8f64799380a295a79f",
                "019f7210055cd7a884d13c4e6a0b6caf1a82348ee42950b7b5247a4b0484709c"),
            ["2.1.63"] = _windows("2.1.63",
                "d7e63e94966b716fa1c073c56d7ce67554505eadea9ccb254eb513027403a026",
                "ad5759b5be7afc4d15fa20949310e64ac8827fa569043e4f2add2f7236ff8880"),
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.system")

local function _installed_exe()
    return path.join(pkginfo.install_dir(),
                     os.host() == "windows" and "claude.exe" or "claude")
end

-- The download IS the executable, not an archive: xlings' auto-extract
-- only fires on recognised compressed extensions, so install_file() is
-- the binary itself and install() just has to move it into place under a
-- stable name (upstream serves it as `claude`, the CN mirror as
-- `claude-<version>-<platform>` — hence the rename rather than a copy).
function install()
    local exe = _installed_exe()
    if os.isfile(exe) then
        return true
    end

    os.tryrm(pkginfo.install_dir())
    os.mkdir(pkginfo.install_dir())
    os.mv(pkginfo.install_file(), exe)

    if os.host() ~= "windows" then
        -- Served over plain HTTP, so the executable bit never survives
        -- the download regardless of what upstream stored.
        system.exec(string.format([[chmod +x "%s"]], exe))
    end

    return os.isfile(exe)
end

function config()
    xvm.add("claude", {
        bindir = pkginfo.install_dir(),
        envs = {
            -- xvm owns which version is on PATH. The native binary's own
            -- updater would install a second copy under
            -- ~/.local/share/claude and put a `claude` on PATH that xim
            -- neither tracks nor can remove, so version management stays
            -- with `xvm use claude@<ver>`.
            DISABLE_AUTOUPDATER = "1",
            -- should be set by user, not hardcoded here
            --CLAUDE_CONFIG_DIR = path.join(pkginfo.install_dir(), "config"),
        }
    })
    return true
end

function uninstall()
    xvm.remove("claude")
    return true
end
