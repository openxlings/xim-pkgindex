-- Written by `mcpp emit xpkg --package` from the okrun-<version>-<os>-<arch>.zip
-- that openkal-image's `release binaries` workflow attaches to its release
-- (each `mcpp pack` of the tool over openkal-platform's hosted arrangement:
-- static on Linux, no SDK on macOS, no MSVC run-time on Windows; from 0.8.3
-- Windows on ARM64 too, built as aarch64-windows-gnu over the MinGW-w64 base),
-- with the index's own parts added: description, authors, license, the CN mirror.
--
-- GLOBAL is the upstream release; CN is the same bytes at
-- gitcode.com/xlings-res/okrun (uploaded with `gtc release upload` and verified
-- by download), so one sha256 serves both. A POSIX package holds the program
-- under bin/ (the root's `okrun` is a convenience script); a Windows one holds
-- okrun.exe at its root -- hence the per-system bindir in config().
package = {
    spec = "2",
    name = "okrun",
    description = "Run ok images (openkal) on Linux, macOS and Windows: the loader that starts an image (.oke) or an image bundle (.okb) of the machine's architecture",

    authors = {"mcpplibs"},
    maintainers = {"https://github.com/openkal-org/openkal-image/graphs/contributors"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/openkal-org/openkal-image",
    docs = "https://github.com/openkal-org/openkal-image#readme",
    homepage = "https://github.com/openkal-org/openkal-image",
    type = "package",
    status = "dev", -- 0.x: the ok-image format and its tools are pre-1.0
    categories = {"openkal", "runtime", "tools"},
    keywords = {"openkal", "loader", "ok-image", "okb", "runtime"},
    archs = {"aarch64", "x86_64"},
    programs = {"okrun"},
    xvm_enable = true,
    -- The command a host starts an image with when the program states a release of okrun that the
    -- host's own loader is not (`runner = "xim:okrun@>=0.10.0"`, which `mcpp emit xpkg` writes from
    -- the images). `revision = 1` below: the versions such a program may take were installed without it.
    runs = {
        ok = { program = "okrun", command = { "${program}", "--argv0=${argv0}", "--", "${file}" } },
    },
    -- 0.5.0 selects the immutable jit1 asset revision. Its package version is
    -- unchanged; the runner retains debugger registration symbols when packed.
    -- 0.5.3 enters an image in its convention's floating-point state
    -- (openkal SPEC 12.2; on Windows a thread began with the x87 at double
    -- precision, under which an image's C library read decimal numbers otherwise).
    -- 0.6.4 names a target by its uname and normalises an image's path (`//`,
    -- `..`), the version openkal-platform 0.28.1 pins.
    -- 0.7.1 enters an image file an image starts through its loader, with the
    -- runner's signature requirements, and ends the program as the image ends
    -- it (openkal-image#42, #43); the version openkal-platform 0.31.1 pins.
    -- 0.7.2 ends a copy of the program, which a library's fork makes, as the
    -- copy ends itself: under 0.7.1 the copy's kal_exit waited for the
    -- runner's task, which the copy does not have (openkal-image#44, #45);
    -- the version openkal-platform 0.31.2 pins.
    -- 0.7.3 is the carrier that, as a package's runner, names itself the
    -- loader (openkal-image#46); the version openkal-platform 0.32.0 pins. Its
    -- archives are the platform-0.32.0 asset revision, built over that
    -- platform's version group (openkal-windows 0.23.1 among it).
    -- 0.7.4 binds openkal.secret (openkal 0.26.2): an image keeps a secret in
    -- the system's store --- the Keychain, Credential Manager, the Secret
    -- Service --- and is told when there is none (openkal-image#49); the
    -- version openkal-platform 0.32.3 pins. Its archives are the
    -- platform-0.32.3 asset revision: over 0.32.2 the macOS runner exported its
    -- weak `operator new', which the Keychain's framework bound to on its own
    -- threads (openkal-musl 0.30.6 links the runner exporting nothing).
    -- 0.7.5 runs an image on Windows over openkal-windows 0.23.4, which supplies
    -- /etc among the preopens --- the system's name servers, hosts table and
    -- trust roots, which an image's C library reads there; under 0.7.4 every
    -- name an image asked went to 127.0.0.1 and no root was trusted
    -- (mcpplibs/openkal#73, openkal-image#51). Built over openkal-platform 0.32.4.
    -- 0.8.0 runs an image of openkal 0.27.1 (`kal_close`, `kal_props`,
    -- `kal_stream_of`, `openkal.conn`, `kal_process_pipe`), the version
    -- openkal-platform 0.33.0 pins; an image of an earlier group that imports a
    -- name 0.27 replaced is refused by 0.8.0 to 0.8.6 and runs on 0.9.0.
    -- The repository moved to github.com/openkal-org/openkal-image; the
    -- releases before 0.8.0 stay where they were published.
    -- 0.8.1 starts what a name's launch record states: a name beside a
    -- `<name>.okrun` record runs the image or program the record names, with
    -- its arguments and environment (openkal-org/openkal-image#5); the
    -- version openkal-platform 0.33.3 pins. Its archives are the
    -- platform-0.33.3 asset revision, built over that platform's group.
    -- 0.8.2 runs over openkal-platform 0.33.4, whose openkal-linux 0.28.2 takes
    -- flock in a lock over a whole file, so an image and a native program that
    -- lock one file exclude each other. Its archives are the platform-0.33.4
    -- asset revision.
    -- 0.8.4 tells a program of the system that a launch record names its own
    -- path as its first argument, as it observes when started by that path:
    -- under 0.8.1 to 0.8.3 it was told the link's, and CMake, which finds its
    -- modules from that argument, stopped with `Could not find CMAKE_ROOT`
    -- (openkal-org/openkal-image#8). Built over openkal-platform 0.33.4.
    -- 0.8.5 passes on as many arguments as a start by name is given: the vector
    -- had a fixed length of 516 words, and a longer start (GSL's libtool gives
    -- `ar` every object) ended with status 127 (openkal-org/openkal-image#9).
    -- 0.8.6 leaves nothing of the runner's on the screen when a program is
    -- interrupted: the call each task of an image waits in was written at every
    -- request to end, one line per task, and is now written for a program that
    -- still runs a second later, and never to a terminal
    -- (openkal-org/openkal-image#10). Built over openkal-platform 0.33.9.
    -- 0.9.0 runs every image an earlier release ran: the 43 names openkal 0.27
    -- replaced are bound again, so an image built over openkal 0.18 to 0.26
    -- needs no runner of its own. An image states the openkal version it needs,
    -- and a runner that lacks a name refuses it before any of it runs, naming
    -- the version; `okrun --version` states the runner's
    -- (openkal-org/openkal-image#11). Built over openkal-platform 0.33.9.
    -- 0.9.1 binds the names openkal 0.27.4 adds; an image that calls one of them
    -- states okrun 0.9.1, and every other image runs as on 0.9.0. A program an
    -- image starts, a shell among them, starts images as programs. The version
    -- openkal-platform 0.33.13 pins (openkal-org/openkal-image#12).
    -- 0.9.2 is 0.9.1 over openkal-windows 0.24.7: on Windows a program an image starts without a
    -- console opens no window, and Ctrl+C is for the program that has the foreground. It binds the
    -- names 0.9.1 does (openkal-org/openkal-image#13).
    -- 0.10.0 has one loader for a process: the images it opens, those they need and those they open
    -- themselves are of one table, and an image asks it for them, as openkal-musl 0.32's `dlopen',
    -- libokrt and plugins do. Every image an earlier release ran runs on it. `okrun --unprepare'
    -- withdraws what `okrun --prepare' installed (0.9.3, which this index does not list)
    -- (openkal-org/openkal-image#14, #15).
    -- 0.10.2 is 0.10.0 over openkal-windows 0.24.10, on which a program that uses up its stack is
    -- reported, where it ended without a word (openkal-org/openkal-image#16), and gives a program that
    -- is started confined the run-time that lies behind a link beside its image, as an installed
    -- libokrt does (openkal-org/openkal-image#18).
    -- 0.10.4 binds the names openkal 0.27.6 adds, over openkal-linux 0.28.12, openkal-macos 0.25.9 and
    -- openkal-windows 0.24.12: an image commits the names of a directory, so that a file that was written
    -- and renamed is there after a loss of power (openkal-org/openkal-image#17, #22). An image that asks for
    -- one of them runs on an earlier okrun as well, and is told there that it is not supported. 0.10.3
    -- changes the tools that make images alone, and is not listed here.
    xpm = {
        linux = {
            source = {
                GLOBAL = "https://github.com/mcpplibs/openkal-image/releases/download/${version}/okrun-${version}-linux-${arch}.zip",
                CN = "https://gitcode.com/xlings-res/okrun/releases/download/${version}/okrun-${version}-linux-${arch}.zip",
            },
            ["latest"] = { ref = "0.10.15" },
            ["0.10.15"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.15/okrun-0.10.15-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.15/okrun-0.10.15-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "be7d8690a2aa5d7b30db91ab60e850e507631da829955f5de1f74e7f24aae253",
                    ["x86_64"] = "7bca9bec026e0bd5a734911d055818f43a188761eb407a4def265b94b51d1f73",
                },
            },
            ["0.10.14"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.14/okrun-0.10.14-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.14/okrun-0.10.14-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "bf57522f9f20bba1b4cd0182716134354dbfa1c24f1a0a3e7e8575a0c876a6f6",
                    ["x86_64"] = "79409986e88f01d6adcf48b0f1d59b581f16f7aad60587644799d5f84fce0228",
                },
            },
            ["0.10.13"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.13/okrun-0.10.13-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.13/okrun-0.10.13-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "ff46ec851cd9f34d51e884e41bd6065dea785414ce6a6a75365fb0debca60952",
                    ["x86_64"] = "87a03c8663703c153225e3326b00f5e0453e128e7c5b2e2f3666bb83f9916533",
                },
            },
            ["0.10.12"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.12/okrun-0.10.12-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.12/okrun-0.10.12-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "8212081fcb2db54eb30ee5e598dc93a18a8b811c309df0c45c5347e557567e2d",
                    ["x86_64"] = "edc91602a8869d61d2bfa81149e2df459e411cd3b851e8bf47ef85ba66a24a9e",
                },
            },
            ["0.10.11"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.11/okrun-0.10.11-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.11/okrun-0.10.11-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "536d08c7dc215486f3d21df5aecdd4ced79dff5cbe42542842f11301671d9145",
                    ["x86_64"] = "d542bc1aab0f2d17a1a6e4b9d767f2d89bdd4573168b814a0ee53287243c867f",
                },
            },
            ["0.10.10"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.10/okrun-0.10.10-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.10/okrun-0.10.10-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "754a40a159a90877ac8e3cf823bddc66cca587b8a0ff70d2c2fa9758dab93579",
                    ["x86_64"] = "ecb707753fb3fbd2f61de5ea3de40feac468f2ab438969477e6fc722f5a79c82",
                },
            },
            ["0.10.9"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.9/okrun-0.10.9-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.9/okrun-0.10.9-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "8642088e6fe954dc825463376c4d7faf06fcc78e472ea53597bf242e21081134",
                    ["x86_64"] = "f318b312e1ff3a05db3d67c84c252eb33ec05525894a4402a2b4abf462d4583c",
                },
            },
            ["0.10.8"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.8/okrun-0.10.8-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.8/okrun-0.10.8-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "fce3184856bc8c1bacebdd223ed1bc943162e5fb6d66f2ae22c03eec234ad071",
                    ["x86_64"] = "922f2430c95dea150ba031a7e916f763fd2643867523aa544735d6cdcc7e85bc",
                },
            },
            ["0.10.7"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.7/okrun-0.10.7-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.7/okrun-0.10.7-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "07cac9848b373992d41428fc5ba6820fd83ff7cffa36fc367a652de7e711c758",
                    ["x86_64"] = "70db6d84442d38e97b5f7f8665ede4a08dc559a228d160a7224e9ff4b0e2ebfd",
                },
            },
            ["0.10.6"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.6/okrun-0.10.6-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.6/okrun-0.10.6-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "d59083f6ce4cc59f11910abbd542b9f38bdcb809dbbb62b63cffafcf43145334",
                    ["x86_64"] = "62ef63eaf8abcddcd474935fe383446de62f0cd9328ef7195df337a368142025",
                },
            },
            ["0.10.5"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.5/okrun-0.10.5-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.5/okrun-0.10.5-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "6ce835199f9f353051b76981b8f1b6aa8bd8c06323d656a389a3828799f8dcee",
                    ["x86_64"] = "e9d1948e4762968edd696825608a52b830e49ff1027f982e2793ac1c40c80d0c",
                },
            },
            ["0.10.4"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.4/okrun-0.10.4-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.4/okrun-0.10.4-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "90a34df7ade32917f388c4acb558b531602b241a438383a7bf66a0edc605be3e",
                    ["x86_64"] = "910ccfdfa4c3d4a5536d8f28b86e40c2ae9e410752d08da49b6f4d96edaf54a4",
                },
            },
            ["0.10.2"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.2/okrun-0.10.2-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.2/okrun-0.10.2-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "c93c6022e0b49e63ee360c42ff59c17ec350239ade472ece5ab25d132a790f16",
                    ["x86_64"] = "927806ae384a764c971e7125809ab39394a2ee7fb25c7fbe0b54694ca78a6663",
                },
            },
            ["0.10.0"] = {
                revision = 1,
                floor = 1,
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.0/okrun-0.10.0-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.0/okrun-0.10.0-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "541792289351e946d5f6a60bb952ef5a66f233494c81fec22918612b9b14dc2b",
                    ["x86_64"] = "573c29b0214b4d120932d0f381612e2c9f72e2dc8805769044a2d8e16429568d",
                },
            },
            ["0.9.2"] = {
                revision = 1,
                floor = 1,
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.9.2/okrun-0.9.2-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.9.2/okrun-0.9.2-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "fb2db968b60e151d1551ae6cf1c9c531df4f25cf6e18d991480c9c2fa51075b2",
                    ["x86_64"] = "0306c53f4ecca25f843823ad842bcf4c8577d4be4c341210ef2ab634b5283e13",
                },
            },
            ["0.9.1"] = {
                revision = 1,
                floor = 1,
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.9.1/okrun-0.9.1-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.9.1/okrun-0.9.1-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "f6835d5ee138661a0938dcd80c052a16920a47a879e39f7776d8de6b680e295f",
                    ["x86_64"] = "ade50eb2c93b9924f11735e3dc9eb57f608a7049bc88656d87e616cca72f1391",
                },
            },
            ["0.9.0"] = {
                revision = 1,
                floor = 1,
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.9.0/okrun-0.9.0-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.9.0/okrun-0.9.0-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "7c48082a5f67679ad4fb4f4a183518666f529c6090e23a636de0175df301daea",
                    ["x86_64"] = "f87924970a4eae4de2f88e2830cde39317f4a7dc14750b4f965792e85634598d",
                },
            },
            ["0.8.6"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.8.6/okrun-0.8.6-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.8.6/okrun-0.8.6-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "fade704c5aea1bf28ef1c9c7f014b3eb5576ad19c0dd6b32b1f476466e86e7d1",
                    ["x86_64"] = "73828bfcd086d426a25db54990737c8ff56f11b26396085c60e3f14b46e70f9a",
                },
            },
            ["0.8.5"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.8.5/okrun-0.8.5-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.8.5/okrun-0.8.5-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "ff4faf6710a14620541d007b7354cd6dd6bb7c0c4869d9412d7ffaa4fce7366f",
                    ["x86_64"] = "4e588b379e470ff41519eff85d4546787423f4a781b5b274004f47b76221a1e3",
                },
            },
            ["0.8.4"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.8.4/okrun-0.8.4-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.8.4/okrun-0.8.4-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "cc1d91f2f61ae3d1064a68d291c14673aede933a5c5ed5d4803305b7cd01b9db",
                    ["x86_64"] = "4b6781df105c2ab993bdf8c4d784ff65e675089770e6b89eaba2de95f566d043",
                },
            },
            ["0.8.3"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.8.3/okrun-0.8.3-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.8.3/okrun-0.8.3-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "70c75be20b452b1a8c66cedb4b789610410e6b85bf584e1155abe205105631d0",
                    ["x86_64"] = "d17061b0b4029e1f04765c0b668eb55461cc524c1943420ab05c6999371589e8",
                },
            },
            ["0.8.2"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.8.2/okrun-0.8.2-platform-0.33.4-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.8.2/okrun-0.8.2-platform-0.33.4-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "4990dde0ecb7d108cf1720f4d858d1e5339c9b1e08c006d48c5b7874c094b8a3",
                    ["x86_64"] = "5aa09e4377c6aa06a3130dae2e619b9f4d6defed699acab1ca3abaca2bd028e7",
                },
            },
            ["0.8.1"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.8.1/okrun-0.8.1-platform-0.33.3-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.8.1/okrun-0.8.1-platform-0.33.3-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "e54960919fb8676e3b82c5146e5476f5da131c74af360a076e9d131238ee8be2",
                    ["x86_64"] = "541212d7775adc470bf319cf661acea9f31a5aff463473f12cddb8ed632fcaba",
                },
            },
            ["0.8.0"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.8.0/okrun-0.8.0-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.8.0/okrun-0.8.0-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "6cb8f1663b9341c9b23bb8497dd33e0a7578af87b356436256631b65f51eb109",
                    ["x86_64"] = "9bf18f6ae3a47832f0237159cd279229d83bcd7511798b3541f943d6ee424cce",
                },
            },
            ["0.7.5"] = {
                url = {
                    GLOBAL = "https://github.com/mcpplibs/openkal-image/releases/download/0.7.5/okrun-0.7.5-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.7.5/okrun-0.7.5-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "9b03b163a4063c8769cb566a9be2282cc8a6179b6b506ba31344507ed10101ee",
                    ["x86_64"] = "6c27353615f59d5573acf1f2f3679588e304620f3270fc3a661ae01557396ed6",
                },
            },
            ["0.7.4"] = {
                url = {
                    GLOBAL = "https://github.com/mcpplibs/openkal-image/releases/download/0.7.4/okrun-0.7.4-platform-0.32.3-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.7.4/okrun-0.7.4-platform-0.32.3-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "aa37c2e8770904401e72a2301148ca85ad9a27dff49b00cb1366e878966ff2ee",
                    ["x86_64"] = "f19d0ab5a6c53093e2b19643b3db30e32abdacd95c960479b2040e70685529cc",
                },
            },
            ["0.7.3"] = {
                url = {
                    GLOBAL = "https://github.com/mcpplibs/openkal-image/releases/download/0.7.3/okrun-0.7.3-platform-0.32.0-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.7.3/okrun-0.7.3-platform-0.32.0-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "9b5afcb0c26655d13905123d21ec5a10f618e4fbbb61a1445da18b5fe60ee6cc",
                    ["x86_64"] = "f3857af8addf52cfb35e0eec388783aba07d33957499dc470f3157dd43de004e",
                },
            },
            ["0.7.2"] = {
                sha256 = {
                    ["aarch64"] = "ce701845456a93961be38ff4b4186c270cc724c4f2df131d1ec706f59a37bb63",
                    ["x86_64"] = "0e5ca35e667d3365c942ef883ce67acb55335f468148bab4d1b39f323bc7aec5",
                },
            },
            ["0.7.1"] = {
                sha256 = {
                    ["aarch64"] = "6eca22a735d1828086cadbaf39f51224549ea67c05388e2103297dae9a967d57",
                    ["x86_64"] = "81803e8a8a5e6dda1cdce5595cc7996d605e70056a19eacab7bf46c4c4b6def1",
                },
            },
            ["0.6.4"] = {
                sha256 = {
                    ["aarch64"] = "d6f66be8684d59e217673fdeb981181525115d49750a3ec1a76a13c47b8f5b9f",
                    ["x86_64"] = "a1d7f166410a04b9cccebd37970c0b213a350abe4d7293cdcdf57dbb01929de9",
                },
            },
            ["0.6.2"] = {
                url = {
                    GLOBAL = "https://github.com/mcpplibs/openkal-image/releases/download/0.6.2/okrun-0.6.2-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.6.2/okrun-0.6.2-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "d8b73bbe3b0db07506fb32c55ef0aac283236d43aa62b28692373806cbbb1af3",
                    ["x86_64"] = "03fa591f6b04b127a893d90d1239aafcb4460c30896d9997f3319db5b251c792",
                },
            },
            ["0.5.3"] = {
                sha256 = {
                    ["aarch64"] = "736292232282a1bb89d2d2d540405a5af59dacaf3a1cf901fe47b432c876cc90",
                    ["x86_64"] = "1f82ca4c1215b8feec6a0598599abaa42fc037a60df6dbb0c6f915871a9e96b0",
                },
            },
            ["0.5.0"] = {
                url = {
                    GLOBAL = "https://github.com/mcpplibs/openkal-image/releases/download/0.5.0/okrun-0.5.0-jit1-linux-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.5.0/okrun-0.5.0-jit1-linux-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "76f63f9949d5fbe39a83d76893ffeee272c34ab04e4771928a8b4ac90710730d",
                    ["x86_64"] = "ec87bc39a7eac3c76b8f97e1e3871e5db1561173c4b644a1494b77c3cb0675f8",
                },
            },
            ["0.4.4"] = {
                sha256 = {
                    ["aarch64"] = "9de409e55e56e9d7fa9cb4c064454d846e9e5037b7a60180b178ae54b8c793b7",
                    ["x86_64"] = "fd76e367f7a1635d070db0bd0f744cd247e3869e5565788f40f8c83079afe655",
                },
            },
            ["0.4.3"] = {
                sha256 = {
                    ["aarch64"] = "d217271dd6db4abfc747f741313ece4a95ffbaf48571f591c22dabee39b19ae0",
                    ["x86_64"] = "4a00a1f5e954039313782e1fe2d532c431bc4f72352dee8a694783761807a5c3",
                },
            },
            ["0.4.2"] = {
                sha256 = {
                    ["aarch64"] = "520fea263887bb809cd1f2a08d7b81f634dec46bd6d1f0c7b797d821ee871def",
                    ["x86_64"] = "a3116aee2771b007b25d73756d612e87003ee1ec64ee55402fb50e9edc732921",
                },
            },
            ["0.3.1"] = {
                sha256 = {
                    ["aarch64"] = "1f3c9ae5e49e24b149d6a41ffca7326ee17783ed3152139a9ffa1e60f8ae7c4b",
                    ["x86_64"] = "3103b2aac055fe6e174aba9dd7192d0e027770a5710aff935f6804fff027323c",
                },
            },
            ["0.3.0"] = {
                sha256 = {
                    ["aarch64"] = "f1ff25ea8ea6cecd8e9d7d212bd2de42ba0d5950db6da157ed83120b72528d74",
                    ["x86_64"] = "60b14920966bec1e37e544ab1e5004d7e13669361b5952cdb408e20c4e2f9b8d",
                },
            },
            ["0.1.9"] = {
                sha256 = {
                    ["aarch64"] = "d1010705720bd800bd8125cc8bd17b5f765417940aaf153de674eef89b3a521a",
                    ["x86_64"] = "f6e40e1e36d1988a7c4cc991a0479b05840b0d23507194b265a02e9e5c1dd734",
                },
            },
            ["0.1.8"] = {
                sha256 = {
                    ["aarch64"] = "4cb38fcd762f5a535c87ee6da83744c43eccc09b57a310c3158ac92be40e06e0",
                    ["x86_64"] = "d0b966f8aa6297c9266ecce8f6b16b6187e28191d716f0d3dd55efdfb9d479f8",
                },
            },
            ["0.1.7"] = {
                sha256 = {
                    ["aarch64"] = "5668eed1c0d4bf36c329aec45d210071d72e803310055e7dd78214edcc9a7b55",
                    ["x86_64"] = "ddaa089c77d79d7b4283fe7ce7b3ec04c9a8e8852f062e9b41e1c4209f315b41",
                },
            },
            ["0.1.6"] = {
                sha256 = {
                    ["aarch64"] = "2bc85d6f915ed570b1b36ae0de3105c3dbae3d9561c197bfa5369968a4977246",
                    ["x86_64"] = "4ffeabbcf1b27de80c261984d1cfd3406066441d98d81ce0394d4c21588c51c4",
                },
            },
            ["0.1.5"] = {
                sha256 = {
                    ["aarch64"] = "74d1e3c61884faf42f12e359d02a11a428172bf70cdce3499f01984a77c8b623",
                    ["x86_64"] = "725328091cb283172ff14d409bb5a3401eb59733ce33907318905fce30b69a2c",
                },
            },
            ["0.1.4"] = {
                sha256 = {
                    ["aarch64"] = "d85a3c80f4af8b04694dc94efce5a2e01d3b8432d588092f557bed11874c0f07",
                    ["x86_64"] = "3c1a0367b8462d7721daacaae5054e1c49fe38706f0bee46dd18b796a659ea42",
                },
            },
            ["0.1.3"] = {
                sha256 = {
                    ["aarch64"] = "09a0ff3174f62a4410000149814f4cd75a726aba0623ee8addf21263d2da417e",
                    ["x86_64"] = "dfcf30f81d38ab2e8dbb9edac186dc7d7ace6da48a44533a9f17425151ef82a9",
                },
            },
        },
        macosx = {
            source = {
                GLOBAL = "https://github.com/mcpplibs/openkal-image/releases/download/${version}/okrun-${version}-macos-${arch}.zip",
                CN = "https://gitcode.com/xlings-res/okrun/releases/download/${version}/okrun-${version}-macos-${arch}.zip",
            },
            ["latest"] = { ref = "0.10.15" },
            ["0.10.15"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.15/okrun-0.10.15-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.15/okrun-0.10.15-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "9f47f0008533b1cf8641528b8d1a88532d96b8ba2d1f8fa63693f23668187465",
                },
            },
            ["0.10.14"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.14/okrun-0.10.14-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.14/okrun-0.10.14-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "911f4457c943f8e070ea7c173a1e9c42d1cbe4d5a712a6d36c9403abdbb37a80",
                },
            },
            ["0.10.13"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.13/okrun-0.10.13-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.13/okrun-0.10.13-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "7b4b5c4cb33e1949cfb3c4a1b11a78ce87ce7814dddc4d173e553b1a3301ab7a",
                },
            },
            ["0.10.12"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.12/okrun-0.10.12-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.12/okrun-0.10.12-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "c2b8255397602773d7b595fb2831884311402363d149eb9b37e07977a7e9a84a",
                },
            },
            ["0.10.11"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.11/okrun-0.10.11-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.11/okrun-0.10.11-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "2929c72881ae1d5bdedf92f701473efa34e422ab65b612201aae1280f26fdd7c",
                },
            },
            ["0.10.10"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.10/okrun-0.10.10-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.10/okrun-0.10.10-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "206c585d5295dbc1d0cef98a0bcdd3229c028ba7d2f87d251516dc329771ae38",
                },
            },
            ["0.10.9"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.9/okrun-0.10.9-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.9/okrun-0.10.9-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "f1bcaa811d5e4f7f95145117f9f06a01ebf47467bc58b91f221336a52089a097",
                },
            },
            ["0.10.8"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.8/okrun-0.10.8-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.8/okrun-0.10.8-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "363fc34ebbe98a0365b7a03beab0fc4c6a2867aa59651c5c2242880a3663e809",
                },
            },
            ["0.10.7"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.7/okrun-0.10.7-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.7/okrun-0.10.7-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "d85a43008c796c52633bf53c56b415067db2ef0d52d78cd76c535f4281717b6e",
                },
            },
            ["0.10.6"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.6/okrun-0.10.6-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.6/okrun-0.10.6-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "2756081f07c0657b89e9f3d42e07a0886bbb4b811feba5cf7282414ba5656e9d",
                },
            },
            ["0.10.5"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.5/okrun-0.10.5-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.5/okrun-0.10.5-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "384a4803f79ee27a0739fd0ad33fe57380f430a245e9f125014e0c35c210b4a0",
                },
            },
            ["0.10.4"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.4/okrun-0.10.4-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.4/okrun-0.10.4-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "658ae0c2242037cc076e23b51468011b892892df98fa83e7fe670e924b4df00f",
                },
            },
            ["0.10.2"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.2/okrun-0.10.2-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.2/okrun-0.10.2-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "59b675bb6e88a3579483538ccdd411d0ba31b78c56ce8ec04ba535a84f56485c",
                },
            },
            ["0.10.0"] = {
                revision = 1,
                floor = 1,
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.0/okrun-0.10.0-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.0/okrun-0.10.0-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "8b13de261a86e139516b820a22410983aaf4fe7060c274c66291cb55a2196b26",
                },
            },
            ["0.9.2"] = {
                revision = 1,
                floor = 1,
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.9.2/okrun-0.9.2-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.9.2/okrun-0.9.2-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "4ae579a2c0b9206df3cebe5b6c48b58071f6d02f75cb9d9dc609114f7bc8b3e5",
                },
            },
            ["0.9.1"] = {
                revision = 1,
                floor = 1,
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.9.1/okrun-0.9.1-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.9.1/okrun-0.9.1-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "21cbcec08f8e828b1ca1ea28af89c987f9ae54ee34e3696216427fb6cb149570",
                },
            },
            ["0.9.0"] = {
                revision = 1,
                floor = 1,
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.9.0/okrun-0.9.0-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.9.0/okrun-0.9.0-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "2942312e22a45328a0e99816b5eb6ad4acf9d30139a3934324186a4977062b39",
                },
            },
            ["0.8.6"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.8.6/okrun-0.8.6-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.8.6/okrun-0.8.6-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "a0c13d0d5283230f39207a8ff6eed061b844b9ac7253a5ccb8c69702542d9f13",
                },
            },
            ["0.8.5"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.8.5/okrun-0.8.5-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.8.5/okrun-0.8.5-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "bc75752fba75a914e033c5b88f4f64322f015a1b509ea72f0adb06fcd2ed5d39",
                },
            },
            ["0.8.4"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.8.4/okrun-0.8.4-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.8.4/okrun-0.8.4-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "73e69a09ad4eb78859cc5cde1b6a6f5e7510be03f8fd7dcfd6a50629996a1a77",
                },
            },
            ["0.8.3"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.8.3/okrun-0.8.3-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.8.3/okrun-0.8.3-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "fee01315538db3cc45a838476a537143a4e8d073a082c926f423f1ccd92d6248",
                },
            },
            ["0.8.2"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.8.2/okrun-0.8.2-platform-0.33.4-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.8.2/okrun-0.8.2-platform-0.33.4-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "d9b0c0a9988526e055b51e6d384b54ae3570b8986e3e4a33259727b5b260a666",
                },
            },
            ["0.8.1"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.8.1/okrun-0.8.1-platform-0.33.3-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.8.1/okrun-0.8.1-platform-0.33.3-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "af3b0775eaf7048518bd6e5a69854c3f992ba54510adedf51c2851d19ecbafe1",
                },
            },
            ["0.8.0"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.8.0/okrun-0.8.0-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.8.0/okrun-0.8.0-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "d6b293c71421a38b11759308bec09a8bb8987f19fa600f48125c5c3d8bff4022",
                },
            },
            ["0.7.5"] = {
                url = {
                    GLOBAL = "https://github.com/mcpplibs/openkal-image/releases/download/0.7.5/okrun-0.7.5-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.7.5/okrun-0.7.5-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "b5e9e160aab637cac69d30226802b524a825cd750c15568e46f5db68b9f826f5",
                },
            },
            ["0.7.4"] = {
                url = {
                    GLOBAL = "https://github.com/mcpplibs/openkal-image/releases/download/0.7.4/okrun-0.7.4-platform-0.32.3-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.7.4/okrun-0.7.4-platform-0.32.3-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "40adf345333af474a82bd18234ddd02be7aa0edd85a20bdd296825d570ab206c",
                },
            },
            ["0.7.3"] = {
                url = {
                    GLOBAL = "https://github.com/mcpplibs/openkal-image/releases/download/0.7.3/okrun-0.7.3-platform-0.32.0-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.7.3/okrun-0.7.3-platform-0.32.0-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "c575ffc8c0ce2f3449eea46ec748e505cc37a1afc5d1b648b38c2221026f40c7",
                },
            },
            ["0.7.2"] = {
                sha256 = {
                    ["aarch64"] = "7d8de4d35c948ab6d37592fa2f1ea78cc32869b114bf0281f8a1444229684bdc",
                },
            },
            ["0.7.1"] = {
                sha256 = {
                    ["aarch64"] = "cd76742fd090f9289ce923dbb2fe9710f103c3c819652d761c8a9b0096f7c53d",
                },
            },
            ["0.6.4"] = {
                sha256 = {
                    ["aarch64"] = "898681454ae1bff3ddb91a1e8f16f636e42a7078eb02e690cb4d38cc80ef2f57",
                },
            },
            ["0.6.2"] = {
                url = {
                    GLOBAL = "https://github.com/mcpplibs/openkal-image/releases/download/0.6.2/okrun-0.6.2-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.6.2/okrun-0.6.2-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "07a39938d2dde06c4deca3045b962abcfbe6d945bbb988f981ae33bedf1d3132",
                },
            },
            ["0.5.3"] = {
                sha256 = {
                    ["aarch64"] = "e3249e8505f9733e6f6970842098887edc0695adf142dca20c190fb12ed5f056",
                },
            },
            ["0.5.0"] = {
                url = {
                    GLOBAL = "https://github.com/mcpplibs/openkal-image/releases/download/0.5.0/okrun-0.5.0-jit1-macos-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.5.0/okrun-0.5.0-jit1-macos-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "ba071296c8d5eca7f628010a4b06e1d6de0c418effa854109bfeae1e9120e6ce",
                },
            },
            ["0.4.4"] = {
                sha256 = {
                    ["aarch64"] = "3ae4a5147ed9ea8aa326b0e9fd9a6d0756c149f9554758b0ddd9a2b736e8f8cc",
                },
            },
            ["0.4.3"] = {
                sha256 = {
                    ["aarch64"] = "2b1a9adb860d0a9bdaa16318d4569b6160f65ab34231786e6ccc9669f60228f1",
                },
            },
            ["0.4.2"] = {
                sha256 = {
                    ["aarch64"] = "7545eb1886a7fc1079284a2a79649df03ca6cdce208c7e07f6e929063aaeb538",
                },
            },
            ["0.3.1"] = {
                sha256 = {
                    ["aarch64"] = "95fb1374cd5333ea94e0ed947275312be38ec3d53699ae7ce859c6a9b2b76873",
                },
            },
            ["0.3.0"] = {
                sha256 = {
                    ["aarch64"] = "f2c031737084146023f2f7f61367bec36ac9beae7cee83d215c0c05e23edd78d",
                },
            },
            ["0.1.9"] = {
                sha256 = {
                    ["aarch64"] = "ca61fcc40d5c959cf1243ca29098b082fc42621fe12d33a386ccabafa258c39d",
                },
            },
            ["0.1.8"] = {
                sha256 = {
                    ["aarch64"] = "d6a3692afc71a3c4d4a950d33b9add9b2df3a34d9580d26abb381a10fe30f363",
                },
            },
            ["0.1.7"] = {
                sha256 = {
                    ["aarch64"] = "67cbe7057a42fa7bfad1fbf8665831a320d15af538225bb9e9f1f22c07a837f2",
                },
            },
            ["0.1.6"] = {
                sha256 = {
                    ["aarch64"] = "0967054374c5835efb140226643fe7515f83480af96e0e7e8bd8ed0befa15a95",
                },
            },
            ["0.1.5"] = {
                sha256 = {
                    ["aarch64"] = "bf3f96589826e8e9dcfb44a3ec7d1a0578935a2cf4c64c2a25c7975036b3009c",
                },
            },
            ["0.1.4"] = {
                sha256 = {
                    ["aarch64"] = "851a89983888ca3a3e313cccdc28edea3926dd994f2c68ed3ce6d21d202fbe4c",
                },
            },
            ["0.1.3"] = {
                sha256 = {
                    ["aarch64"] = "e15ace24913b697b583ca8b172e9701b68288500f3744f36ec6d764bd4e091d7",
                },
            },
        },
        windows = {
            source = {
                GLOBAL = "https://github.com/mcpplibs/openkal-image/releases/download/${version}/okrun-${version}-windows-${arch}.zip",
                CN = "https://gitcode.com/xlings-res/okrun/releases/download/${version}/okrun-${version}-windows-${arch}.zip",
            },
            ["latest"] = { ref = "0.10.15" },
            ["0.10.15"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.15/okrun-0.10.15-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.15/okrun-0.10.15-windows-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "b90127858420f2b146e66fb41b0470aa55da66fe53b091ffee925982f8b073fb",
                    ["x86_64"] = "23a74d5a70c35f25be9d42dab4cddad9b9c5a5fcc1ebe314ae0549a6be0d2ff3",
                },
            },
            ["0.10.14"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.14/okrun-0.10.14-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.14/okrun-0.10.14-windows-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "c654f73484fb56a736f6b3965cb6e068c4ec25574be31417e3efbf502b31a8ed",
                    ["x86_64"] = "db1e596c8e6bef8c97c072b4e2c2cd5b36ce7c3bfeefd35ff56aeb1adb0d249c",
                },
            },
            ["0.10.13"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.13/okrun-0.10.13-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.13/okrun-0.10.13-windows-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "0947091fb656fcf68f7f68f034cd88bbfbaedac245904bf1bf849eff47f95cb3",
                    ["x86_64"] = "aa619df350e6910b94efce17e8888b3c007f5a56a3a1c91fd9c7a844204ac7ce",
                },
            },
            ["0.10.12"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.12/okrun-0.10.12-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.12/okrun-0.10.12-windows-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "4a75cb02f36c1f9aa791ea7b783411d68a63b125a0e9652d48238914fa460b67",
                    ["x86_64"] = "33cf1cd4ca126639e7c19a255004e3cae35241a97789c1fd78f33fef089cbce3",
                },
            },
            ["0.10.11"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.11/okrun-0.10.11-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.11/okrun-0.10.11-windows-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "1322d52f6728c3d6528f0b8a0889cedf1670650ee59bf0d71fe06f3fbaea2007",
                    ["x86_64"] = "7053155aaff06c98b16008b05ca50716092ff5481a3f54417ba76ebb9f01ea58",
                },
            },
            ["0.10.10"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.10/okrun-0.10.10-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.10/okrun-0.10.10-windows-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "f2b67e9c4e9930dbd504972a58cda89f7cbcd1950e1b7d17f743ff526ee7b990",
                    ["x86_64"] = "e37b0ddd12d2916f322adfb287e8341587f5bceaa9160bb5b21cd479e3177d7d",
                },
            },
            ["0.10.9"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.9/okrun-0.10.9-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.9/okrun-0.10.9-windows-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "33995e28b24a36930f36f36ceefeb2807d14aec44163370dd7548e405010903b",
                    ["x86_64"] = "c2a3739c9a1c1490a9c9fc73052172d1d4a5547b0a2a291c3d44500299608c50",
                },
            },
            ["0.10.8"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.8/okrun-0.10.8-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.8/okrun-0.10.8-windows-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "b2576e0241c815f44e5cc453b161ba89c115aaf972cbf0950c3ca40d91066b49",
                    ["x86_64"] = "405649545e8afffeec18e364eb77cecf9e470523f5d20acf23501bb5c7be62fb",
                },
            },
            ["0.10.7"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.7/okrun-0.10.7-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.7/okrun-0.10.7-windows-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "72ade61a355bc2d2b50e600613257fbca789b0f66f30e6904a3dc3d3b9e7cb39",
                    ["x86_64"] = "0f493e084da45ddf6bbba1a27434edf94700a86987b466ac43162a144b4b7ec6",
                },
            },
            ["0.10.6"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.6/okrun-0.10.6-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.6/okrun-0.10.6-windows-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "1c49b50f0214c53cf460a55beaf42a1082a3cfffec5f2e5d4156b859882abca5",
                    ["x86_64"] = "152035ed75a4aecec3ecf7c683729536016b4c9a15c36fb11444f035d69da2ef",
                },
            },
            ["0.10.5"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.5/okrun-0.10.5-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.5/okrun-0.10.5-windows-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "bb97cb571a13c0800b11b938b08fe4f653ce07025fbdb3ba9a841c36a0cbcb91",
                    ["x86_64"] = "c025e917f1e67f0f7ea79dcb1c03177f12ad532d4260ba84c15a61341c1bbf2f",
                },
            },
            ["0.10.4"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.4/okrun-0.10.4-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.4/okrun-0.10.4-windows-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "1bdf9dfac59d34aa8a0c70d174951d580d4ae6939641a3487dc6d8b2f7b8f4e7",
                    ["x86_64"] = "a8f79b3e04269144516cea5a8612c11ed8493a759e838edcfe359ac6c00636b9",
                },
            },
            ["0.10.2"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.2/okrun-0.10.2-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.2/okrun-0.10.2-windows-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "8ff3316439b4b074cd1fb48dd30f9a8dc32e6f84466e7931c0f16762dbd6616b",
                    ["x86_64"] = "511be307ba2254be2ff8067f2f718209846c2fcbf35a7b4df77dabb2c1be6dac",
                },
            },
            ["0.10.0"] = {
                revision = 1,
                floor = 1,
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.10.0/okrun-0.10.0-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.10.0/okrun-0.10.0-windows-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "e7372a25ef88d4bdb658943951754af9237a79ea8dd3cc4423c228a211bf6b2a",
                    ["x86_64"] = "24547924a9680236c348c6e8b114c3877b7b0a94742b4bfbe346ac676af5dcf2",
                },
            },
            ["0.9.2"] = {
                revision = 1,
                floor = 1,
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.9.2/okrun-0.9.2-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.9.2/okrun-0.9.2-windows-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "2992ce798f712324c7102d008e131713c17031a2a79cdbec0acf76e668b51219",
                    ["x86_64"] = "9e7e7b94aa916cc51f6e2356632d90ceaecc89977c2972eecf3be628e0f2d9e2",
                },
            },
            ["0.9.1"] = {
                revision = 1,
                floor = 1,
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.9.1/okrun-0.9.1-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.9.1/okrun-0.9.1-windows-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "ead5264c9f28cf648786fb3d24ab1f41c809e67babc5d2b42e516af976bbfdd1",
                    ["x86_64"] = "94dcca25093482ddebb7f3af37c890fab67fe1273dc300c12e8750c4a99a68c9",
                },
            },
            ["0.9.0"] = {
                revision = 1,
                floor = 1,
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.9.0/okrun-0.9.0-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.9.0/okrun-0.9.0-windows-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "7adb8a33181f2ff9478b396a359c44ce6b307bec0ab5ab2b55f7c0373d3d355b",
                    ["x86_64"] = "a6f8aa5a3bd208d6b3da06651aee934c7d3adfc9e01ec484f9ffc8b5e86e51b9",
                },
            },
            ["0.8.6"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.8.6/okrun-0.8.6-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.8.6/okrun-0.8.6-windows-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "dfe8abe4241b1bed2abaca64d7653878275a8f97add41fcb52d0dfcdf8b207df",
                    ["x86_64"] = "0ac9f06f1aa45dcbb11cbf36b3c1a83cc71427a50672b0ebf9b4803599520b0d",
                },
            },
            ["0.8.5"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.8.5/okrun-0.8.5-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.8.5/okrun-0.8.5-windows-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "ac7bb109a348c39b40787a5f26da481923e619d76a322d18245066e7888f56e0",
                    ["x86_64"] = "9a83ebfd8eea9a70121a2d90a53af6ac28b2627a14f9ba3b35e7490c27789d0b",
                },
            },
            ["0.8.4"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.8.4/okrun-0.8.4-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.8.4/okrun-0.8.4-windows-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "4fef87732dad24f89f54d89323ed85dd4cd099de336894469b4b44f87376d620",
                    ["x86_64"] = "6b0e053c68b2f5aeae25a5c4c3137ad4fca3c8554ca545d79f5493ce317eb546",
                },
            },
            ["0.8.3"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.8.3/okrun-0.8.3-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.8.3/okrun-0.8.3-windows-${arch}.zip",
                },
                sha256 = {
                    ["aarch64"] = "db77e0d1b339a03ae39b48003fb1ce631299f8e1b74b3716761e528dd62e78ec",
                    ["x86_64"] = "4b98e0a8e12bb1846c4dc5e71fb9b2a4e9e324981d374a73d35c8591caccf7b8",
                },
            },
            ["0.8.2"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.8.2/okrun-0.8.2-platform-0.33.4-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.8.2/okrun-0.8.2-platform-0.33.4-windows-${arch}.zip",
                },
                sha256 = {
                    ["x86_64"] = "a6da649b02b33945198536a60822642b0e8f2fdb8a44f890303f01c8c76a0e08",
                },
            },
            ["0.8.1"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.8.1/okrun-0.8.1-platform-0.33.3-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.8.1/okrun-0.8.1-platform-0.33.3-windows-${arch}.zip",
                },
                sha256 = {
                    ["x86_64"] = "ec8ab87e4cac2329c71be2100f65aa7371f301c415c2778df3a2949a47b110df",
                },
            },
            ["0.8.0"] = {
                url = {
                    GLOBAL = "https://github.com/openkal-org/openkal-image/releases/download/0.8.0/okrun-0.8.0-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.8.0/okrun-0.8.0-windows-${arch}.zip",
                },
                sha256 = {
                    ["x86_64"] = "1096fb887aefe611bcbaaa22e3a7ea31fb27340ca14acd191619c6dd1ac1d457",
                },
            },
            ["0.7.5"] = {
                url = {
                    GLOBAL = "https://github.com/mcpplibs/openkal-image/releases/download/0.7.5/okrun-0.7.5-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.7.5/okrun-0.7.5-windows-${arch}.zip",
                },
                sha256 = {
                    ["x86_64"] = "69edf325b6190a340f306c89174246bd285b91e0cca6a0da7279f69752ed03ec",
                },
            },
            ["0.7.4"] = {
                url = {
                    GLOBAL = "https://github.com/mcpplibs/openkal-image/releases/download/0.7.4/okrun-0.7.4-platform-0.32.3-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.7.4/okrun-0.7.4-platform-0.32.3-windows-${arch}.zip",
                },
                sha256 = {
                    ["x86_64"] = "1f045ab769e1b48b6778ec298ef001377f894cce1b3b8af842074b904d624f67",
                },
            },
            ["0.7.3"] = {
                url = {
                    GLOBAL = "https://github.com/mcpplibs/openkal-image/releases/download/0.7.3/okrun-0.7.3-platform-0.32.0-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.7.3/okrun-0.7.3-platform-0.32.0-windows-${arch}.zip",
                },
                sha256 = {
                    ["x86_64"] = "00c24f635cd66b4e465afc4c81c7f59af0694a96c5abe0a3336cca1b9b9a0c56",
                },
            },
            ["0.7.2"] = {
                sha256 = {
                    ["x86_64"] = "be28e0a50fcbc6b188e6c19ee1b023c797df5a605ebf1787e2f839a8290e4112",
                },
            },
            ["0.7.1"] = {
                sha256 = {
                    ["x86_64"] = "051e74d9e09361617980d386d20a4e8f8d19f15bcbd823fb3911b7807eb0d28a",
                },
            },
            ["0.6.4"] = {
                sha256 = {
                    ["x86_64"] = "f43477b46b83436af7850d7c4505b542b1cc643a5193de8353f64d1fd619926a",
                },
            },
            ["0.6.2"] = {
                url = {
                    GLOBAL = "https://github.com/mcpplibs/openkal-image/releases/download/0.6.2/okrun-0.6.2-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.6.2/okrun-0.6.2-windows-${arch}.zip",
                },
                sha256 = {
                    ["x86_64"] = "e24f1035fab5c095a26b46fbbdb52cbc8e8c19dd687d2c9ca968a07e3b1d8901",
                },
            },
            ["0.5.3"] = {
                sha256 = {
                    ["x86_64"] = "00b57b29131edb9b131d6f9b03e28b9b93ff19945770b054efdcd057e6691151",
                },
            },
            ["0.5.0"] = {
                url = {
                    GLOBAL = "https://github.com/mcpplibs/openkal-image/releases/download/0.5.0/okrun-0.5.0-jit1-windows-${arch}.zip",
                    CN = "https://gitcode.com/xlings-res/okrun/releases/download/0.5.0/okrun-0.5.0-jit1-windows-${arch}.zip",
                },
                sha256 = {
                    ["x86_64"] = "58eeaaf64cf111194897f5ebee4c1a3ce546431589164a23e35e6663bb385d8e",
                },
            },
            ["0.4.4"] = {
                sha256 = {
                    ["x86_64"] = "1adc1bfcef6a90f9edabf4b265ae547ff8663a522758a949c175d4079aa2c5ca",
                },
            },
            ["0.4.3"] = {
                sha256 = {
                    ["x86_64"] = "029e857c96b93a5abb2e560fc0cf8f0d59a3108c4e9be62386e514e11ba31cbd",
                },
            },
            ["0.4.2"] = {
                sha256 = {
                    ["x86_64"] = "ff2d119e93cb69c7fe41f9123c91f8b9361c01296dccf6ee8aa27152b9c9659c",
                },
            },
            ["0.3.1"] = {
                sha256 = {
                    ["x86_64"] = "ee233584eb9c8d3e248117e9915eaa3616ae7823a982c6194ddf3824af835b87",
                },
            },
            ["0.3.0"] = {
                sha256 = {
                    ["x86_64"] = "6a500781d62dc3822fa092d8f26bfb39174065e37c945365fd014dd270966017",
                },
            },
            ["0.1.9"] = {
                sha256 = {
                    ["x86_64"] = "4f9d53ac77ff223c83dafca87fe2cc5640d941f7824c67dd16d43e9e717f746f",
                },
            },
            ["0.1.8"] = {
                sha256 = {
                    ["x86_64"] = "4bb1f1cdc86775ee4de228161972c3566fd1378e45273099015d1ec349dfa75c",
                },
            },
            ["0.1.7"] = {
                sha256 = {
                    ["x86_64"] = "f775bbb89dd5b00d08445b381f7f37324a4d59787e45b955eefd0b80d871f1ec",
                },
            },
            ["0.1.6"] = {
                sha256 = {
                    ["x86_64"] = "09a646a821a4eabc74b30a03d7d69936d9fd87cdeec2970234ece576ff1f7e6d",
                },
            },
            ["0.1.5"] = {
                sha256 = {
                    ["x86_64"] = "a58a6bdab9ca1e25690ff81372c06f3692b32a8a61a17b98f1d5ca546dbde368",
                },
            },
            ["0.1.4"] = {
                sha256 = {
                    ["x86_64"] = "978e39f9c715a5bf21067ef2f28c46442402b2a96d47ff696c6ea822e789653d",
                },
            },
            ["0.1.3"] = {
                sha256 = {
                    ["x86_64"] = "738c17d4d8b95b6db956a247f246d68f87a73532ddddfcd8437b594538336125",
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
    local bindir = { linux = "bin", macosx = "bin", windows = "." }
    local opts = { bindir = path.join(pkginfo.install_dir(), bindir[os.host()]) }
    xvm.add("okrun", opts)
    return true
end

function uninstall()
    xvm.remove("okrun")
    return true
end
