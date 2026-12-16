# Reviewed `latest` promotion to an already-listed version

Date: 2026-12-16
Status: implemented in openxlings/xpkgindex-update#21 (squash commit
`e5f4375ad387349f49a829101bdbbc5b4c43a6f4`) and adopted in xim-pkgindex by the pin bump
that carries this note. Design context:
`.agents/docs/2026-12-16-llvm-2313-support-completeness-design.md` (D9).

## Why

Automatic updater runs are strictly append-only: a bot proposal may move `latest` only to a
version it just appended. A reviewed index change, however, sometimes promotes `latest` to a
version that is already listed — for example the LLVM 23.1.3 support change adds Linux
aarch64 `llvm-dev@23.1.3` and moves `latest` from 22.1.8 to the already-published 23.1.3
entries across the LLVM line. The old guard rejected that reviewed move even though every
target entry was published and preserved.

## Rule

- **Automatic updates (unchanged):** `latest` must advance to a strictly newer version
  newly appended in the same change.
- **Reviewed change (`--reviewed`):** `latest` may advance to a strictly newer version
  already present in the previous table. The target must exist on every platform block that
  names it as `latest`; its published entry stays protected by the existing preservation
  rules (a corrective `revision`, `floor` or gained architecture remains allowed, arbitrary
  entry changes do not).
- **Verification:** `verify --reviewed` verifies an already-listed target's full declared
  matrix and every configured resource, including source-template entries, and reports the
  asset with `kind: "existing-latest"`. Non-reviewed guard and verification behavior is
  unchanged.

## Changes

Updater (`openxlings/xpkgindex-update#21`):

- `src/xpkgindex_update/adapters/xim_pkgindex.py`: `guard(..., reviewed=True)` accepts the
  promotion and requires the target on every platform naming it as `latest`;
  `verify_candidates(..., reviewed=True)` collects the existing target and verifies its
  resources, with source-template fallback and architecture checks.
- `tests/test_latest_advance.py`: refusal for automatic moves, backward/equal and missing
  target/platform, entry-change rejection, metadata/hook fixes, resource verification for
  plain and source-template targets.
- `docs/usage.md`, `README.md`: document the reviewed promotion and verification report.

Index (`openxlings/xim-pkgindex`, this change):

- `UPDATER_COMMIT` in `ci-candidates.yml` and `xpkgindex-update.yml`, the literal `ref` in
  `ci.yml` and `ci-tools.yml`, and the literal in `tests/test_ci_architecture.py` move from
  `7de05b9` to `e5f4375`.
- `docs/13-ci-mirror-and-update.md` and `docs/zh/13-ci-mirror-and-update.md`: the behavior
  paragraph.
- `pkgs/l/llvm.lua`, `llvm-tools.lua`, `llvm-dev.lua`, plus `libllvm@23.1.3` and
  `libcxx-headers@23.1.3`: reviewed promotion of the LLVM line to 23.1.3.

## Verification

- Updater: `pytest` 256 passed (CI ubuntu/windows/macos, Python 3.11 and 3.13); ruff clean.
- Index: `pytest tests/test_ci_architecture.py tests/test_autoupdate_*.py` pass with the
  merged updater source; `autoupdate-ci.py` guard/verify dry-runs against this branch pass.
- Full CI on both pull requests.
