-- OfficeCLI: standalone native Office document authoring and inspection CLI.
-- Release v1.0.163 publishes raw binaries (not archives) for Linux, macOS,
-- and Windows on x86_64 and aarch64. Checksums below are from the upstream
-- SHA256SUMS release asset and were checked against downloaded bytes.
package = {
    spec = "2",
    name = "officecli",
    description = "AI-friendly command-line tool to create, read, and edit Office documents",
    homepage = "https://officecli.ai",
    authors = {"iOfficeAI"},
    maintainers = {"iOfficeAI"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/iOfficeAI/OfficeCLI",
    docs = "https://github.com/iOfficeAI/OfficeCLI#readme",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"cli", "office", "ai", "tools"},
    keywords = {"officecli", "office", "docx", "xlsx", "pptx", "documents"},

    programs = {"officecli"},
    xvm_enable = true,

    extensions = {
        autoupdate = {
            source = "https://github.com/iOfficeAI/OfficeCLI/releases",
            resources = {
                GLOBAL = {
                    required = true,
                    url = {
                        linux = {
                            x86_64 = "https://github.com/iOfficeAI/OfficeCLI/releases/download/${tag}/officecli-linux-x64",
                            aarch64 = "https://github.com/iOfficeAI/OfficeCLI/releases/download/${tag}/officecli-linux-arm64",
                        },
                        macosx = {
                            x86_64 = "https://github.com/iOfficeAI/OfficeCLI/releases/download/${tag}/officecli-mac-x64",
                            aarch64 = "https://github.com/iOfficeAI/OfficeCLI/releases/download/${tag}/officecli-mac-arm64",
                        },
                        windows = {
                            x86_64 = "https://github.com/iOfficeAI/OfficeCLI/releases/download/${tag}/officecli-win-x64.exe",
                            aarch64 = "https://github.com/iOfficeAI/OfficeCLI/releases/download/${tag}/officecli-win-arm64.exe",
                        },
                    },
                },
            },
        },
    },

    xpm = {
        linux = {
            -- Upstream publishes a trimmed, self-contained .NET 10 bundle,
            -- not NativeAOT. The host ELF needs glibc + the GCC runtime;
            -- CoreCLR dlopens ICU at startup and OpenSSL for document I/O.
            -- xlings elfpatch applies the loader/RPATH from these exports.
            deps = {
                runtime = {"xim:glibc@>=2.39", "xim:gcc-runtime@15.1.0", "xim:icu@78.3", "xim:openssl@3.1.5"},
            },
            source = "https://github.com/iOfficeAI/OfficeCLI/releases/download/v${version}/officecli-linux-${arch_alias}",
            ["latest"] = {ref = "1.0.163"},
            ["1.0.163"] = {
                arch_alias = {x86_64 = "x64", aarch64 = "arm64"},
                sha256 = {
                    x86_64 = "ba4d75d293aefee222659793074d569a3f94a34a28e2894bfe6d018015cffa95",
                    aarch64 = "94dd4e1e5db095d2eec691a74c6fd508bf4b651432aade07d41a217cf997ff83",
                },
            },
        },
        macosx = {
            source = "https://github.com/iOfficeAI/OfficeCLI/releases/download/v${version}/officecli-mac-${arch_alias}",
            ["latest"] = {ref = "1.0.163"},
            ["1.0.163"] = {
                arch_alias = {x86_64 = "x64", aarch64 = "arm64"},
                sha256 = {
                    x86_64 = "d9737acd91771bcdbc33850423a7edc4a805cc8dd4053a910cd88401baba630c",
                    aarch64 = "12bbe7c322a4114533bcc115e8ff6255917a35de0432c85111be534c82a9cbe1",
                },
            },
        },
        windows = {
            source = "https://github.com/iOfficeAI/OfficeCLI/releases/download/v${version}/officecli-win-${arch_alias}.exe",
            ["latest"] = {ref = "1.0.163"},
            ["1.0.163"] = {
                arch_alias = {x86_64 = "x64", aarch64 = "arm64"},
                sha256 = {
                    x86_64 = "8c351bff88728b538f2754bbfd3a09ea2cf6199c78a9e4feeca717d0135a9f56",
                    aarch64 = "0ef9eff51e2df2ee7cdbfa35e3b5660914412bd288960ce0323c43720856f7f9",
                },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")

local function executable_path(dir, windows)
    return dir .. (windows and "/officecli.exe" or "/officecli")
end

function installed()
    local dir = pkginfo.install_dir()
    return os.isfile(dir .. "/officecli") or os.isfile(dir .. "/officecli.exe")
end

function install()
    local src = pkginfo.install_file()
    local is_windows = tostring(src):lower():match("%.exe$") ~= nil
    local dir = pkginfo.install_dir()
    local target = executable_path(dir, is_windows)

    os.tryrm(dir)
    fs.mkdir_p(dir)
    os.mv(src, target)
    if not is_windows then
        system.exec(string.format([[chmod +x "%s"]], target))
    end

    if not os.isfile(target) then
        error("officecli: executable missing after install at " .. target)
    end
    return true
end

function config()
    xvm.add("officecli", {bindir = pkginfo.install_dir()})
    return true
end

function uninstall()
    xvm.remove("officecli")
    return true
end
