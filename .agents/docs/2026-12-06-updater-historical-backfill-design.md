# Historical backfill of a version an architecture was never published for

Status: implemented in openxlings/xpkgindex-update#20 (section 7 records what was built and
where it differs from the proposal) and adopted here by the pin pull request that carries this
note. Sections 0 to 6 are the design as it was reviewed.
Base: xim-pkgindex `origin/main` at `b4e9f5fa`; xpkgindex-update `4324e8e`
(`UPDATER_COMMIT` in `ci-candidates.yml` and `xpkgindex-update.yml`; also the head of the
updater's `main` on 2026-12-06). Reporter's issue: openxlings/xpkgindex-update#19
(`xim:node@18.20.8` on Windows x86_64).

How the facts were established, on 2026-12-06:

- *verified*: run, in throw-away directories, with the pinned updater and
  `.github/scripts/autoupdate-ci.py` against a copy of `origin/main`; upstream URLs fetched.
- *from source / docs*: read in `xim_pkgindex.py`, `docs/usage.md`, `tests/test_xim.py`.
- *built*: the updater change of section 7, run with its tests and against the node case.

---

## 0. Core points

1. **The report is right, and it is two problems.** `verify --reviewed` rejects the Windows
   `18.20.8` entry twice, in two different checks: (A) every platform must *add* the version in
   this diff, and (B) the entry's architectures must *equal* the declared matrix. A is already
   solved by an opt-in that exists today; only B needs new design.
2. **A needs no updater change for node.** `divergence = "platform"` lets a reviewed PR add a
   version to a subset of platforms. node's own header already says its platform version sets
   "differ ON PURPOSE" (`platform_versions_diverge = true`). Measured on the unmodified updater:
   with that one line, A passes and only B remains. (The issue rules `divergence` out because
   "future Node releases are shared across platforms"; node's declaration says otherwise.)
3. **B is a policy, not an accident.** `docs/usage.md` says a backfill "keeps the platform,
   architecture, required region, SHA256 ... checks", and `tests/test_xim.py::
   test_historical_backfill_keeps_coverage_region_and_hash_rules` pins "architecture matrix".
   The check is what catches "the author forgot an architecture". Relaxing it for every reviewed
   backfill (the issue's proposal) passes node but removes that catch.
4. **Proposal: declare where upstream began publishing a cell.** One optional key,
   `extensions.autoupdate.since = { windows = { aarch64 = "19.9.0" } }`. A historical backfill
   may then omit exactly the cells whose floor is above its version, and nothing else. Without
   the key, behaviour is byte-for-byte today's.
5. **Small and measured.** +41 / -10 lines in `xim_pkgindex.py`; the 231 existing updater tests
   still pass; 15 new tests; the node case passes all four CI steps with real downloads (both
   regions, 57,565,180 bytes, hashes equal the issue's).
6. **Order of work matters.** `config()` rejects unknown `autoupdate` keys, so an index
   descriptor cannot declare `since` until both workflows' `UPDATER_COMMIT` pins move. Updater
   PR first, pin bump (maintainer, `.github/**`), then the node PR.

## 1. The two checks (verified)

Reproduced with `pkgs/n/node.lua` plus a Windows `18.20.8` entry (x86_64 only, GLOBAL and CN):

| step | result |
|---|---|
| `audit`, `guard --reviewed` | exit 0 |
| `matrix` | one job: `xim:node@18.20.8 windows/x86_64` |
| `verify --reviewed` | exit 1, `candidate additions must cover every platform` |

`verify_candidates` (`xim_pkgindex.py`):

- **A**: `additions[p] = entries after - entries before` per platform; unless the package is
  platform-divergent, every `additions[p]` must equal the union. linux and macosx already carry
  `18.20.8`, so their additions are empty and the check fails.
- **B**: for each platform that adds the version, the entry's architectures must equal the
  matrix declared in `extensions.autoupdate.resources`. That has three spellings in the code
  (a template with a `sha256` table, one artifact naming its architectures, an explicit
  per-architecture map) and all three compare with equality. A fourth comparison, found while
  testing the named-artifact spelling, refuses an entry whose architectures differ from the
  platform's newest entry (`candidate names other architectures than the platform's entries`). Node 18 has no Windows arm64
  build: `win-arm64.zip` is 404 for 18.20.8 and 19.8.1, 200 for 19.9.0 and 20.0.0, so an honest
  entry cannot name `aarch64`.

Other facts checked: upstream's `SHASUMS256.txt` for 18.20.8 gives the `win-x64.zip` hash the
issue quotes; the npmmirror (CN) copy has the same bytes (the verify step compares them).

## 2. Part A: use what exists

```lua
extensions = { autoupdate = {
    ...,
    divergence = "platform",   -- node: per-platform version sets differ on purpose
} }
```

- Allows a reviewed change to add a version to a subset of platforms. Each addition still needs
  the declared architecture matrix (B), explicit URL and SHA256 literals, and byte verification.
- Stops enforcing that the platforms' `latest` refs agree. For node they do agree today, and
  its header says they should; keep that sentence next to the new line so a later reader sees it
  is not enforced by the updater.
- Automatic advancement is unchanged (`docs/usage.md`: an update-ready plan must still beat
  every platform's newest version and complete the whole matrix).
- Measured: unmodified updater, node with this line only: `guard` 0, `matrix` 1 job,
  `verify` fails at B (`candidate resource architecture matrix differs from declaration`).

Not proposed here: merging the two flags that mean the same thing on one package
(`platform_versions_diverge`, read by the index's parity test, and `autoupdate.divergence`,
read by the updater). It would remove a second answerer, but `divergence` also relaxes
`latest`, so it is a separate decision.

## 3. Part B: `since`

```lua
extensions = { autoupdate = {
    source = "https://github.com/nodejs/node/releases",
    resources = { ... },                       -- unchanged: the full matrix
    divergence = "platform",
    since = { windows = { aarch64 = "19.9.0" } },
} }
```

`since[platform][arch] = V` records a fact about upstream: it first published that cell at `V`.

**Rule.** For a *historical* addition `v` on platform `P` (`v` is not newer than every existing
version, as `historical()` already decides):

- `required(P, v)` = the declared cells of `P` except those with `since[P][arch] > v`.
- The entry's architecture set `E` must satisfy `required(P, v) ⊆ E ⊆ declared(P)` and `E ≠ ∅`.
- Every member of `E` is verified exactly as today: explicit URL and SHA256 literals, required
  regions, CN-redirect checks, bytes and hash.

**What does not change.**

- An update candidate (newer than everything) still carries exactly the declared matrix.
  `append`, `check_package`, `matrix`, `audit`, `guard` are untouched.
- A `shared` cell (one artifact, no architecture) takes no floor.
- With no `since` key, `required = declared` and the check is today's.
- An entry may still *carry* a cell below its floor (a backport); it is verified like any other.
  The floor only removes the obligation to carry it.

**Validation (`config` / `validate_config`).**

- `since` is a table of platform -> architecture -> version string, and each version is
  `ordered` (the same test `historical()` uses).
- Each `(platform, arch)` must be a cell of the declared matrix, so a typo fails instead of
  silently relaxing nothing.
- Unknown keys are already rejected, so an older updater fails closed on a descriptor that
  declares `since`.

**Evidence a reviewer should require in the PR that adds a floor:** `HEAD` of the cell's URL at
the version below the floor (404) and at the floor (200), as in section 1.

## 4. Why not the simpler options

| option | passes node | keeps "forgot an architecture" | cost |
|---|---|---|---|
| A. relax B for every reviewed historical backfill (the issue) | yes (measured) | no, review only | breaks `test_historical_backfill_keeps_..._rules` |
| **B. `since` floors (this proposal)** | yes (measured) | yes, outside declared floors | one optional key, three call sites share one helper |
| C. per-version list `absent = { ["18.20.8"] = { windows = {"aarch64"} } }` | yes | yes | exact and handles gaps; the descriptor grows with every backfilled version |
| D. a marker in the xpkg entry | would | no | an updater concern added to the spec clients read; rejected |
| E. a CI flag such as `--allow-partial-arch` | yes | no | not visible in the index, not durable; rejected |
| F. do nothing | no | yes | Windows `18.20.8` stays unlisted, which node's header already says on purpose |

C is the fallback if a floor proves too coarse (availability that is not monotonic in the
version). F is a legitimate answer if nobody needs Windows `18.20.8`.

## 5. Risks and limits

- **Monotonic availability is assumed.** A floor cannot say "present, absent, present". Use C
  for that case.
- **A floor set too high relaxes too much; too low is merely strict.** The PR evidence above
  and review are the control; the updater cannot check upstream's history.
- **Drops are not covered.** A new release that loses a cell stays `waiting-assets`; an `until`
  would be a separate feature.
- **Candidate-job coverage.** `autoupdate-ci.py candidates()` builds one native job per
  architecture the entry names, so a backfill is installed natively only for those. Windows
  x64 is a CI runner; this was not run locally.
- **Tests exercise the explicit-map spelling.** The template and named-artifact spellings share
  the helper but the new tests do not reach them yet (section 6).

## 6. Change list

Updater (`openxlings/xpkgindex-update`):

- `adapters/xim_pkgindex.py`: allow `since` in `config()`; check it in `validate_config()`; one
  helper `accepts(...)` replaces the three `==` comparisons and the named-artifact form check in
  `verify_candidates()`; the loops walk the entry's architectures, not the declared ones;
  `historical()` is evaluated once per version, before the loop.
- `docs/usage.md`: one paragraph beside the backfill text, and the sentence that today says
  "each addition still needs the full declared architecture matrix" gets its exception.
- `tests/test_since.py`: the cases of section 7, including the template and named-artifact
  spellings.

Index (`openxlings/xim-pkgindex`), after the pin moves:

- `UPDATER_COMMIT` in `ci-candidates.yml` and `xpkgindex-update.yml`, the literal `ref` in `ci.yml`
  and `ci-tools.yml`, and the literal in `tests/test_ci_architecture.py` (maintainer; `.github/**`).
- `docs/13-ci-mirror-and-update.md`: the same paragraph, in the autoupdate section.
- `pkgs/n/node.lua` (the contributor's PR): `divergence`, `since`, the Windows `18.20.8` entry.
  node has no package note under `.agents/docs/`, so none is appended.

Rollback: delete the `since` line from a descriptor; the updater change is additive.

## 7. Implementation (openxlings/xpkgindex-update#20)

- `xim_pkgindex.py`: +41 / -10. Existing tests: 231 pass. New tests (`tests/test_since.py`): 15,
  all pass (246 total). They cover: a cell below its floor may be omitted; at or above the
  floor it is still required; one floored cell leaves the others required; a cell below its
  floor may be given and is still hash-checked; no floor means today's refusal; a floor never
  relaxes an update candidate; the floor must name a declared cell and an ordered version; the
  template and the named-artifact spellings, each with and without a floor.
- Not as first prototyped: the named-artifact spelling also needed the form check relaxed (above),
  and its loop had to walk the named architectures, not the declared ones; both were caught by
  the new tests, not by the node case, which uses the explicit-map spelling.
- Node case (`divergence` + `since`): `audit`, `guard --reviewed`, `matrix` exit 0 (one job,
  `windows/x86_64`); `verify --reviewed` exit 0, 2 requests, 57,565,180 bytes, one `historical`
  asset `windows/x86_64`.
- The issue's blanket relaxation, prototyped the same way, also passes node and fails exactly one
  existing test (the "architecture matrix" case), which is the policy it would reverse.

## 8. Decisions

Taken as recommended (1 to 4); 5 is open.

1. **A**: accept `divergence = "platform"` for node with no updater change? Unify it with
   `platform_versions_diverge` later, or never?
2. **B**: floors (recommended), the per-version list (C), or the issue's blanket relaxation (A)?
3. **Scope**: historical backfill only (recommended; update candidates keep the full matrix), or
   also validate candidates against floors?
4. **Name**: `since` (short, but sits at the top of `autoupdate`); alternatives `arch_since`,
   `first_release`.
5. **Not built, left for later**: reject a floor above an existing entry that carries the cell;
   list the omitted cells in the verify report so a reviewer sees "windows aarch64 not required
   below 19.9.0".
6. **Who files it**: the contributor's issue stays open as the report; the updater PR and the pin
   bump are maintainer work.
