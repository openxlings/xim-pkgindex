# Rivulo

Rivulo is a desktop download manager with a headless queue. The development
package exposes the `rivulo` command in the `farnaherry` namespace.

## Source and provenance

Use the unmodified portable archives from the [upstream release](https://github.com/FarnaHerry/rivulo/releases/tag/v0.1.4).
Rivulo is MIT licensed. Keep the separate aria2-next engine and its GPL
notices with the application. No repack or build step is needed.

- Linux x86_64 uses the tarball, Windows x86_64 the portable zip and macOS
  arm64 the application bundle zip. Only these archive layouts were checked.
- Compare each download with the release's SHA256SUMS. No CN mirror is configured.
- Review the engine location and runtime dependencies before updating manually.

## Linking and hooks

The Linux executable links dynamically against glibc, the GCC runtime and
the GTK graphics and networking stack. The Linux runtime list also includes
X11, font and Vulkan libraries. Keep the macOS bundle intact so that the
engine remains relative to the executable in Contents/MacOS.

Installation checks for the application, engine and platform metadata.
Only Rivulo is registered with xvm. Removal drops that route. Browser
extensions and native host registration remain separate user actions.

## Verification

In an isolated xlings home, register the recipe with `xlings config --add-xpkg`,
install `farnaherry:rivulo@0.1.4`, run `rivulo engine` and remove the package.
Linux x86_64 reported aria2-next 3.1.5. Windows and macOS checks covered
archive hashes and layout only. The GUI was not exercised.

## Revision log

- 2026-12-20 — Added 0.1.4.
