#!/usr/bin/env python3
"""OpenHarmony's device bridge, one archive for each host, from the `toolchains` part of its SDKs.

usage: hdc.py <out-dir> <version> <toolchains-<host>-<arch>-<version>.zip>...
"""
import io, json, re, sys, tarfile, zipfile
from pathlib import Path

HOSTS = {("linux", "x64"): "linux-x86_64", ("darwin", "x64"): "macos-x86_64", ("darwin", "arm64"): "macos-aarch64",
         ("windows", "x64"): "windows-x86_64"}


def main() -> int:
    out, version, seen = Path(sys.argv[1]), sys.argv[2], set()
    for source in map(Path, sys.argv[3:]):
        host = HOSTS[re.match(r"toolchains-([a-z]+)-([a-z0-9]+)-", source.name).groups()]
        sdk = zipfile.ZipFile(source)
        stated = json.loads(sdk.read("toolchains/oh-uni-package.json"))["version"]
        if stated != version:
            sys.exit(f"{source.name} is of the SDK {stated}, not {version}")
        suffix = {"windows": ".dll", "macos": ".dylib"}.get(host.split("-")[0], ".so")
        program = "hdc.exe" if host.startswith("windows") else "hdc"
        root = f"hdc-{version}-{host}"
        files = {name: sdk.read(f"toolchains/{name}") for name in (program, "libusb_shared" + suffix, "NOTICE.txt")}
        files["README.provenance"] = (f"hdc of OpenHarmony's SDK {version} for {host}: {', '.join(files)} of {source.name}, "
                                      "unmodified. Licence: Apache-2.0; libusb: LGPL-2.1-or-later; NOTICE.txt is the SDK's.\n").encode()
        if host.startswith("windows"):
            with zipfile.ZipFile(out / f"{root}.zip", "w", zipfile.ZIP_DEFLATED) as archive:
                for name in sorted(files):
                    archive.writestr(zipfile.ZipInfo(f"{root}/{name}", (1980, 1, 1, 0, 0, 0)), files[name], zipfile.ZIP_DEFLATED)
        else:
            with tarfile.open(out / f"{root}.tar.xz", "w:xz", format=tarfile.PAX_FORMAT) as archive:
                for name in sorted(files):
                    info = tarfile.TarInfo(f"{root}/{name}")
                    info.size, info.mode, info.mtime = len(files[name]), 0o755 if name == program else 0o644, 0
                    archive.addfile(info, io.BytesIO(files[name]))
        seen.add(host)
    if seen != set(HOSTS.values()):
        sys.exit(f"no SDK for {', '.join(sorted(set(HOSTS.values()) - seen))}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
