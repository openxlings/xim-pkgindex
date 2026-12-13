package = {
    spec = "2",
    name = "pdfcpu",
    description = "PDF processor for validating, creating, merging and transforming PDF documents",
    homepage = "https://pdfcpu.io/",
    repo = "https://github.com/pdfcpu/pdfcpu",
    docs = "https://pdfcpu.io/",
    authors = { "The pdfcpu Authors" },
    licenses = { "Apache-2.0" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools" },
    keywords = { "pdf", "document", "merge", "validate" },
    programs = { "pdfcpu" },
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/pdfcpu/pdfcpu/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/pdfcpu/pdfcpu/releases/download/${tag}/pdfcpu_${version}_Linux_x86_64.tar.xz",
                        aarch64 = "https://github.com/pdfcpu/pdfcpu/releases/download/${tag}/pdfcpu_${version}_Linux_arm64.tar.xz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/pdfcpu/pdfcpu/releases/download/${tag}/pdfcpu_${version}_Darwin_x86_64.tar.xz",
                        aarch64 = "https://github.com/pdfcpu/pdfcpu/releases/download/${tag}/pdfcpu_${version}_Darwin_arm64.tar.xz",
                    },
                    windows = {
                        x86_64 = "https://github.com/pdfcpu/pdfcpu/releases/download/${tag}/pdfcpu_${version}_Windows_x86_64.zip",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/pdfcpu/pdfcpu/releases/download/v${version}/pdfcpu_${version}_Linux_${arch_alias}.tar.xz",
            ["latest"] = { ref = "0.16.4" },
            ["0.16.4"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "3271fdd66f4ec32f5a6282f85630f83b92e98d4db7e407cc0f56d9b543f63ecd",
                    aarch64 = "8625744a60b5f008183822e194a376ea920a3df67f283f8f1afb1677a36d0101",
                },
            },
        },
        macosx = {
            source = "https://github.com/pdfcpu/pdfcpu/releases/download/v${version}/pdfcpu_${version}_Darwin_${arch_alias}.tar.xz",
            ["latest"] = { ref = "0.16.4" },
            ["0.16.4"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "5b0d83326a7e70cbf4feca4df14f90a2066527a4a6b50e80a7276f6d4fbc1702",
                    aarch64 = "1e6232848fcb3d13060e3e8f5d95c4fdd6334cd66a7a547f5f451ca6dc5459d0",
                },
            },
        },
        windows = {
            source = "https://github.com/pdfcpu/pdfcpu/releases/download/v${version}/pdfcpu_${version}_Windows_x86_64.zip",
            ["latest"] = { ref = "0.16.4" },
            ["0.16.4"] = {
                sha256 = { x86_64 = "faf6c51d6f54d96a8c1ad5beee02143460b8ae97bd9630cbab1a253adaa43558" },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    return {
        pkginfo.platform() == "windows" and "pdfcpu.exe" or "pdfcpu",
        "LICENSE.txt",
        "README.md",
    }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local stem = archive:match("([^/]+)%.tar%.xz$") or archive:match("([^/]+)%.zip$")
    assert(stem, "pdfcpu: expected an official tar.xz or ZIP archive")
    payload.unpack{ extracted = stem, strip = 1 }
    return payload.require(required_files())
end

function config()
    xvm.add("pdfcpu", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("pdfcpu")
    return true
end
