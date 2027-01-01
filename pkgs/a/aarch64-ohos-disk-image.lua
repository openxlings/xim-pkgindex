-- aarch64-ohos-disk-image: OpenHarmony 7.0 for aarch64, the disks of Eclipse Oniro's emulator (release v7.0.7) as
-- compressed qcow2, with the kernel, the first root and the profile dirun boots them by (docs/12-disk-image-assets.md).
-- The package is named by the GUEST's architecture, as aarch64-freebsd-disk-image is: an x86_64 machine
-- installs it to run programs for aarch64-linux-ohos in QEMU's translator. ohos-disk-image is the x86_64 guest.
--
--     dirun --profile {pkg:aarch64-ohos-disk-image}/dirun.toml --emulator {pkg:qemu-system}/bin/qemu-system-aarch64 -- {}
--
-- The disks are in the order the system's own tables name them (vda to vdd); what a run delivers is the fifth, a tar
-- archive, unpacked where the system lets a program be started. Nothing of a run is kept: every disk is opened with a
-- temporary overlay. The system's console is a root shell, which the system starts at the first line written to it.
--
-- Measured (dirun 0.8.0, QEMU 9.2.4, x86_64 host): translated, a
-- program of the host's file system started and its output back 52 s after the start.
package = {
    spec = "3",
    homepage = "https://github.com/eclipse-oniro4openharmony/device_board_oniro",
    name = "aarch64-ohos-disk-image",
    description = "OpenHarmony 7.0 (aarch64), the system of Eclipse Oniro's emulator with a serial console, as qcow2 disks for emulator runners; with the dirun profile that boots it",

    maintainers = {"https://github.com/xlings-res/ohos-disk-image"},
    licenses = {"Apache-2.0"},
    repo = "https://github.com/eclipse-oniro4openharmony/device_board_oniro",
    docs = "https://github.com/Sunrisepeak/dirun/blob/main/docs/profiles.md",

    type = "package",
    -- Host arches: the disks are data, booted by qemu-system-aarch64 wherever that runs.
    archs = {"x86_64", "aarch64"},
    status = "dev",
    categories = {"runner", "openharmony"},
    keywords = {"openharmony", "harmonyos", "ohos", "oniro", "disk-image", "qcow2", "dirun", "runner"},

    xpm = {
        linux = {
            strip = 1,
            ["latest"] = { ref = "7.0.7" },
            ["7.0.7"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/ohos-disk-image/releases/download/7.0.7/ohos-disk-image-7.0.7-aarch64.tar.gz",
                    CN     = "https://gitcode.com/xlings-res-1/ohos-disk-image/releases/download/7.0.7/ohos-disk-image-7.0.7-aarch64.tar.gz",
                },
                sha256 = { x86_64 = "c46df3732ca2774974fd03480b36d24d8b5f554f2a2245e5aa17808f2f427ee4", aarch64 = "c46df3732ca2774974fd03480b36d24d8b5f554f2a2245e5aa17808f2f427ee4" },
            },
        },
        macosx = {
            strip = 1,
            ["latest"] = { ref = "7.0.7" },
            ["7.0.7"] = {
                url = {
                    GLOBAL = "https://github.com/xlings-res/ohos-disk-image/releases/download/7.0.7/ohos-disk-image-7.0.7-aarch64.tar.gz",
                    CN     = "https://gitcode.com/xlings-res-1/ohos-disk-image/releases/download/7.0.7/ohos-disk-image-7.0.7-aarch64.tar.gz",
                },
                sha256 = "c46df3732ca2774974fd03480b36d24d8b5f554f2a2245e5aa17808f2f427ee4",
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.fs")
import("xim.libxpkg.path")

-- How this system boots and runs a command (dirun's profile format).
local profile = [=[
# OpenHarmony 7.0, aarch64 (the package aarch64-ohos-disk-image): QEMU's `virt' machine. vda, vdb and vdc are the misc, system
# and vendor disks at fixed places of the bus; vdd is /data, the image of this profile; vde is the disk of files.
name = "openharmony-7.0-aarch64"

[machine]
arch   = "aarch64"
type   = "virt,gic-version=3"
cpu    = "max,pauth-impdef=on"
memory = 3072
smp    = 4
image  = "userdata.qcow2"
args   = ["-nic", "none", "-kernel", "{profile-dir}/Image", "-initrd", "{profile-dir}/ramdisk.img",
          "-drive", "if=none,id=misc,format=qcow2,snapshot=on,file={profile-dir}/updater.qcow2", "-device", "virtio-blk-pci,drive=misc,addr=01",
          "-drive", "if=none,id=system,format=qcow2,snapshot=on,file={profile-dir}/system.qcow2", "-device", "virtio-blk-pci,drive=system,addr=02",
          "-drive", "if=none,id=vendor,format=qcow2,snapshot=on,file={profile-dir}/vendor.qcow2", "-device", "virtio-blk-pci,drive=vendor,addr=03",
          "-device", "virtio-gpu-pci,xres=360,yres=720,max_outputs=1,addr=10",
          "-append", "loglevel=4 video=Virtual-1:360x720 console=ttyAMA0,115200 panic=5 init=init root=/dev/ram0 rw ohos.boot.hardware=emulator ohos.boot.timeout_ratio=20 ohos.boot.appfreeze_ratio=9999 ohos.required_mount.system=/dev/block/vdb@/usr@ext4@ro,barrier=1@wait,required ohos.required_mount.vendor=/dev/block/vdc@/vendor@ext4@ro,barrier=1@wait,required ohos.required_mount.misc=/dev/block/vda@/misc@none@none=@wait,required"]

# A line written before the system serves its console is lost, so the first one waits for a service it starts later.
[[boot]]
expect  = "renderservice\\.ready"
send    = ""
timeout = 600

[[boot]]
expect  = "# "

# From here on the console is the command's: the system's own messages stay in its log.
[command]
prepare  = ["echo 1 > /proc/sys/kernel/printk"]
line     = "echo @@BEGIN@@; {env}{argv} < /dev/null; echo @@STATUS=$?@@"
env      = "env {assignments} "
quote    = "posix"
begin    = "@@BEGIN@@"
status   = "@@STATUS=(\\d+)@@"
line-max = 200
script   = "sh {script}"

[files]
form  = "tar"
mount = ["mkdir -p /data/local/tmp/dirun && cd /data/local/tmp/dirun && tar xf /dev/block/vde", "cd /data/local/tmp/dirun"]
at    = "/data/local/tmp/dirun"

[relay]
report = "/data/local/tmp/dirun/dirun-mtest.ndjson"
]=]

function install()
    local dir = pkginfo.install_dir()
    fs.write(path.join(dir, "dirun.toml"), profile)
    return fs.is_file(path.join(dir, "system.qcow2")) and fs.is_file(path.join(dir, "Image"))
end

-- Data, not a program: the package name is registered so a home knows it has it; a runner names the files under its root.
function config()
    xvm.add(package.name)
    return true
end

function uninstall()
    xvm.remove(package.name)
    return true
end
