# Paniterm

Namespace `paniterm`, the upstream's owner: the package is `paniterm:paniterm`.

Paniterm is a desktop SSH and terminal client. The command is `paniterm`.

## Source

Use the [official release](https://github.com/Paniterm/Paniterm/releases/tag/v0.2.7)
(Apache-2.0). The Linux x86_64 tarball, macOS arm64 disk image and Windows
x86_64 zip match the SHA-256 digests in GitHub release metadata.
There is no CN mirror. Review the bundled loader when updating manually.

## Linking and hooks

On Linux, retain the top-level launcher and point the application and libc
interpreters at the matching bundled loader. The launcher locates the GTK
libraries and HuxerUI resources. On macOS, mount the image read-only, copy
the app bundle and detach. On Windows use the portable zip.
The hooks add and remove the xvm route without editing shell profiles.

## Verification

Linux x86_64 installation, shim lookup and bundled loader dependency
resolution passed. No GUI or SSH session was opened. macOS and Windows
were not run.

## Revision log

- 2026-12-20 — Added 0.2.7.
