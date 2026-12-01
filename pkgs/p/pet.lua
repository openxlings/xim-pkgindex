-- Official v1.0.1 flat tarballs verified against pet_1.0.1_checksums.txt.
-- Upstream ships six targets; this matrix is restricted to the architectures
-- currently provided by xim:fzf (Linux/Windows x86_64, macOS aarch64).
-- Missing per-platform architecture hashes deliberately fail closed.
package = {
    spec = "2",
    name = "pet",
    description = "Simple command-line snippet manager with interactive search",
    homepage = "https://github.com/knqyf263/pet",
    authors = {"knqyf263"},
    maintainers = {"knqyf263"},
    licenses = {"MIT"},
    repo = "https://github.com/knqyf263/pet",
    docs = "https://github.com/knqyf263/pet#readme",
    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "tools"},
    keywords = {"pet", "snippet", "command", "search"},
    programs = {"pet"},
    xvm_enable = true,
    extensions = {
        autoupdate = {
            source = "https://github.com/knqyf263/pet/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/knqyf263/pet/releases/download/${tag}/pet_${version}_linux_amd64.tar.gz",
                        },
                        macosx = {
                            aarch64 = "https://github.com/knqyf263/pet/releases/download/${tag}/pet_${version}_darwin_arm64.tar.gz",
                        },
                        windows = {
                            x86_64 = "https://github.com/knqyf263/pet/releases/download/${tag}/pet_${version}_windows_amd64.tar.gz",
                        },
                    },
                },
            },
        },
    },
    xpm = {
        linux = {
            -- Upstream's default selector is fzf; the x86_64 binary also links
            -- glibc (libresolv.so.2, libpthread.so.0, libc.so.6).
            deps = {
                runtime = {"xim:fzf", "xim:glibc@>=2.39"},
                -- 0.18.0 corrupts this Go ELF when adding RPATH.
                build = {"xim:patchelf@>=0.19.3"},
            },
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/pet
                GLOBAL = "https://github.com/knqyf263/pet/releases/download/v${version}/pet_${version}_linux_${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/pet/releases/download/${version}/pet_${version}_linux_${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "1.0.1" },
            ["1.0.1"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "be6ca6b64953f3c63430b1519382bdf56a062a03944b9a3723513b285c91dd20",
                },
                revision = 1,
            },
        },
        macosx = {
            deps = {"xim:fzf"},
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/pet
                GLOBAL = "https://github.com/knqyf263/pet/releases/download/v${version}/pet_${version}_darwin_${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/pet/releases/download/${version}/pet_${version}_darwin_${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "1.0.1" },
            ["1.0.1"] = {
                arch_alias = { aarch64 = "arm64" },
                sha256 = {
                    aarch64 = "f3ba11bc1cb2b2edc8725648e52d871e417eaa76d8b1c12fa8e24e4f1c704f03",
                },
                revision = 1,
            },
        },
        windows = {
            deps = {"xim:fzf"},
            source = {
                -- CN = the same bytes at gitcode.com/xlings-res/pet
                GLOBAL = "https://github.com/knqyf263/pet/releases/download/v${version}/pet_${version}_windows_${arch_alias}.tar.gz",
                CN = "https://gitcode.com/xlings-res/pet/releases/download/${version}/pet_${version}_windows_${arch_alias}.tar.gz",
            },
            ["latest"] = { ref = "1.0.1" },
            ["1.0.1"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "49c8346998958774513ee65977d8b9d9a327f76ca3a32caaa30ce1c98dadd64a",
                },
                revision = 1,
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    local windows = tostring(pkginfo.install_file()):match("_windows_") ~= nil
    return {windows and "pet.exe" or "pet", "LICENSE", "README.md"}
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local parent = assert(archive:match("^(.*)/[^/]+$"), "pet: archive parent is missing")
    local dir = pkginfo.install_dir()
    -- The runtime pre-extracts these flat tarballs beside the archive.
    os.tryrm(dir)
    fs.mkdir_p(dir)
    for _, file in ipairs(required_files()) do
        local src = parent .. "/" .. file
        if not os.isfile(src) then error("pet: missing extracted file " .. src) end
        os.mv(src, dir .. "/" .. file)
    end
    if os.isdir(parent .. "/misc") then os.mv(parent .. "/misc", dir .. "/misc") end
    payload.require(required_files())
    return true
end

function config()
    xvm.add("pet", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("pet")
    return true
end
