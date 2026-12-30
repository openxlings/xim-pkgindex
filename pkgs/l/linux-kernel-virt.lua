package = {
    -- macOS and Windows have it from r4 on (below); Linux carries the revisions before it.
    platform_versions_diverge = true,
    spec = "1",

    homepage = "https://www.kernel.org",
    name = "linux-kernel-virt",
    description = "A Linux 6.12 LTS kernel for virtual machines (Luban's virt boot profile): virtio, virtio-fs, ext4, initramfs and the serial console built in, no modules",

    authors = {"Linus Torvalds and the kernel community"},
    licenses = {"GPL-2.0-only"},
    repo = "https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"system", "kernel"},
    keywords = {"linux", "kernel", "vmlinuz", "luban", "virt", "qemu", "kvm"},

    -- kernel.org's linux-6.12.x (checked against its sha256sums.asc), the
    -- architecture's defconfig + kvm_guest.config + tools/res/luban/kernel-virt.config,
    -- built by this index on the architecture itself (tools/res/build.sh,
    -- res-build.yml). At the systemd location lib/modules/<release>/vmlinuz
    -- (with its config); a root links it at /usr/lib/modules/<release>.
    -- A VM boots it with nothing to load -- what luban try and the L3 private
    -- machine need; a real machine's hardware is linux-kernel's (generic).
    xpm = {
        linux = {
            ["latest"] = { ref = "6.12.112-r4" },
            -- r4: kernel-virt.config adds what an environment inside a machine asks for -- overlayfs (its root
            -- is layers), memory and processor limits for a group of processes, program formats of its own --
            -- and pvpanic and virtio's sound card. The same 6.12.112 source.
            ["6.12.112-r4"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "405bb9541ecf8fffda107bbf406825b7190fdeeb4e3975f1062d7cc2cd68acdd",
                    aarch64 = "e344e4c91d4b79bcc6d11b5de035d22306427e3aee8931c77a1c866b0cd47978",
                },
            },
            -- r3: kernel-virt.config adds DRM, virtio-gpu, the fbdev emulation
            -- and sync files, built in -- a machine's GPU through virgl when its
            -- host's qemu has GL (xlings design 2026-10-20 WuXian §7.5). The
            -- same 6.12.112 source.
            ["6.12.112-r3"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "6d009f49f23554d61239deea0bca9389c5cb42cb8cbbc2f1171dc46e7ec1ef44",
                    aarch64 = "7bff423eb7f1110bcb59882dd88ce08c5a55f5997938b8110db92f6232511d3f",
                },
            },
            -- r2: kernel-virt.config adds UDMABUF -- KWin 6.8's software
            -- rendering allocates from /dev/udmabuf (xlings: 2026-10-18 Luban
            -- OS distribution design §13.3). The same 6.12.112 source.
            ["6.12.112-r2"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "b0bfd6d1ba96e42780c3d51664481eb2736bd3cf4c5b83c71b81a986a3ff2dcf",
                    aarch64 = "ac3d504752e81033b0aa8a67a2bbd7bb28003ea9e8d095b6ef3f19ec100d831a",
                },
            },
            -- r1: kernel-virt.config adds FUSE_FS and VIRTIO_FS -- a Mac's Luban
            -- host machine and its machines share by virtio-fs (xlings: Luban
            -- OS part 4 §6.6). The same 6.12.112 source; its release is 6.12.112-virt.
            ["6.12.112-r1"] = {
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "e5cc9036e22f41be9fbd44e9764bcab08af2ea4fbd8b3e152e0b8558df28b2c7",
                    aarch64 = "c071d6eebf8c9f140019a201612481bbb83b035fbdd587684a3ae2fc617c852d",
                },
            },
            ["6.12.112"] = {
                -- 1: its scope link is lib/vmlinuz-virt -- linux-kernel's is
                -- lib/vmlinuz, and two sources for one link refused the
                -- scope's next sysroot update.
                revision = 1,
                floor = 1,
                url = "XLINGS_RES",
                sha256 = {
                    x86_64 = "2bc2642c524ea758ac44bc8a6044c9a66b41e65921522cdf369e210679ffa8a9",
                    aarch64 = "d22bc60224590e4658e155c04bba395fd4fefa4c28d6c11f445685db4c54690c",
                },
            },
        },
        -- THE SAME ARCHIVES WHERE THE HOST IS NO LINUX: a machine of Luban's boots this kernel there too, by the
        -- system's own hypervisor (docs/12-systems.md of luban-os/luban), and it is a file that nothing of the
        -- host runs. A machine is of its host's architecture: aarch64 on macOS, x86_64 on Windows.
        macosx = {
            ["latest"] = { ref = "6.12.112-r4" },
            ["6.12.112-r4"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/linux-kernel-virt/releases/download/6.12.112-r4/linux-kernel-virt-6.12.112-r4-linux-aarch64.tar.gz",
                    CN = "https://gitcode.com/xlings-res/linux-kernel-virt/releases/download/6.12.112-r4/linux-kernel-virt-6.12.112-r4-linux-aarch64.tar.gz",
                },
                sha256 = { aarch64 = "e344e4c91d4b79bcc6d11b5de035d22306427e3aee8931c77a1c866b0cd47978" },
            },
        },
        windows = {
            ["latest"] = { ref = "6.12.112-r4" },
            ["6.12.112-r4"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/linux-kernel-virt/releases/download/6.12.112-r4/linux-kernel-virt-6.12.112-r4-linux-x86_64.tar.gz",
                    CN = "https://gitcode.com/xlings-res/linux-kernel-virt/releases/download/6.12.112-r4/linux-kernel-virt-6.12.112-r4-linux-x86_64.tar.gz",
                },
                sha256 = { x86_64 = "405bb9541ecf8fffda107bbf406825b7190fdeeb4e3975f1062d7cc2cd68acdd" },
            },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")

-- lib/modules/<release>: the kernel's own release name (6.12.112-virt for
-- 6.12.112 and its config revisions, 6.12.112-r1, alike).
local function modules_dir()
    local base = path.join(pkginfo.install_dir(), "lib", "modules")
    for _, d in ipairs(os.dirs(path.join(base, "*")) or {}) do return d end
    return path.join(base, pkginfo.version() .. "-virt")
end

function install()
    local dir = pkginfo.install_dir()
    if not os.isfile(path.join(modules_dir(), "vmlinuz")) then
        local payload = "linux-kernel-virt-" .. pkginfo.version()
        if os.isdir(payload) then
            os.tryrm(dir)
            os.mv(payload, dir)
        end
    end
    -- Elsewhere no root is projected from it: who starts a machine opens the file.
    if not is_host("linux") then return os.isfile(path.join(modules_dir(), "vmlinuz")) end
    -- Its own name for the scope's lib/ (linux-kernel's is vmlinuz): two
    -- kernels in one scope are two names, not two sources for one.
    local own = path.join(modules_dir(), "vmlinuz-virt")
    if not os.isfile(own) then
        fs.remove(own)
        fs.symlink("vmlinuz", own)
    end
    return os.isfile(path.join(modules_dir(), "vmlinuz")) and os.isfile(own)
end

function config()
    if not is_host("linux") then return true end
    -- A library entry, not a program: a root's projection takes the
    -- payload's lib/modules from it.
    xvm.add("linux-kernel-virt", {
        type = "lib",
        bindir = modules_dir(),
        filename = "vmlinuz-virt",
        alias = "vmlinuz-virt",
    })
    return true
end

function uninstall()
    if is_host("linux") then xvm.remove("linux-kernel-virt") end
    return true
end
