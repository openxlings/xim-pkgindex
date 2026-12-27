# rumdl

Namespace `rvben`, the upstream's owner: the package is `rvben:rumdl`.

The stable `rumdl` command lints and formats Markdown.

## Source

Use the [official release](https://github.com/rvben/rumdl/releases/tag/v0.4.2)
(MIT). All four SHA-256 values match GitHub release metadata. Automatic
updates track Linux musl and macOS archives for x86_64 and aarch64.
There is no CN mirror. Windows awaits MSVC runtime verification.

## Linking and hooks

Linux uses static musl binaries. The flat archives need no prefix stripped.
Spec 3 extracts them directly into the installation directory. The hook
checks for the binary and LICENSE. Configuration and removal manage the
xvm route without changing the user's shell profile.

## Verification

On Linux x86_64, `rumdl check` accepted a document with sequential
headings and reported MD001 for a jump from heading level one to three.
Other targets were not run natively.

## Revision log

- 2026-12-20 — Added 0.4.2.
