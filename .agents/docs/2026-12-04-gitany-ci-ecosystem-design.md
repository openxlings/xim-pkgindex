# gitany × xim-pkgindex: one platform client for the ecosystem's CI

Status: implemented on 2026-12-04 (section 9 records what was built, what differs from the
design, and what was measured on the way). Sections 2 to 8 are the design as it was reviewed.
Base: `origin/main` at `93717998`; gitany `2026.12.3.5` (`95d83dc`); tinyhttps `0.3.6`.
Supersedes `2026-12-04-ci-supplement-2-residual-risks.md`. Companion:
`2026-12-04-ci-supplement-optimization.md` (token readiness, GitCode enablement sequence).

How the facts were established, on 2026-12-04:

- *verified*: run with gitany 2026.12.3.5 installed through xlings in a throw-away
  `XLINGS_HOME`; reads only, writes only as `--dry-run`.
- *from source*: read in the named repository, not exercised.
- *proposed*: design, not yet built.

---

## 0. Core points

1. **One client, one contract.** Four things hold a token in this repository's CI today:
   gitany, `gh`, `urllib`, and `git` over HTTPS. The design moves every platform API call behind
   gitany's typed verbs and its `gitany.v1` envelope, called from one Python module.
2. **gitany is a general tool; xim-pkgindex and local work are its cases.** Every gitany item
   below is justified by a CI scenario *and* a local one (table in 4.1). Nothing in gitany names
   a consumer, and nothing is added that only this repository needs.
3. **gitany's weak layer is transport.** A read that stalls inside a TLS record never times
   out: the cause is in tinyhttps, reproduced natively and under OpenKal (N10), and it is what
   the `kal_stream_read` stalls were. Bodies are held whole in memory with a 256 MiB cap, and
   eleven existing `xlings-res` assets are larger; the credential-free download hop still fails
   on some hosts (gitany#14).
4. **The CI side gets simpler with what gitany already has.** `GITANY_TOKEN_<PLATFORM>` creates
   an account from the environment and a runner's `CI` variable already turns on the CI rules
   (*verified*, *from source*). A step names its token in its own `env:`. No `auth add`, no home
   state, no job-level secret, no `--ci` flag.
5. **Four decisions (section 3):** freeze the legacy pointer; add a minimal `file get | put` to
   gitany; report the new findings as one comment on gitany#20, put the new nouns and flows in
   one proposal issue, and let the gitany pull request close them with #13–#16; link the design
   by permalink in that comment instead of editing the issue.
6. **One implementation pull request per repository, each in that repository's own form
   (7.2):** tinyhttps (streamed request body), gitany (the profile release), xim-pkgindex (CI on
   that release). xlings gets issues only and is outside this plan. Settings changes are not
   pull requests and go first.
7. **Settings are done; the CN index is still frozen, and now for a code reason.** Since
   2026-12-04 the publishing secrets live in their environments and a branch is refused by the
   gate (2.4). Re-enabling the GitCode index was tried the same day and rolled back: the
   publisher has two defects that only a real run shows (2.4). The CN pointer stays at
   `464dc9b9` until the xim-pkgindex pull request fixes them, and nothing alarms on it.
8. **Measured cost:** release train 8 failures in 18 runs since 2026-12-03; push to
   train-complete 73–523 s; the index leg itself is 9 s. Time is lost to failures and silent
   freezes, not to slow steps.

---

## 1. Scope, layering, principles

```text
 platforms      GitHub · GitCode · Gitee · GitLab
     ▲
 gitany         typed verbs · mirror plans · one envelope · one credential exit
     ▲            (transport: tinyhttps · runtime: okrun/OpenKal · build: mcpp)
 cases          CI: xim-pkgindex (index, mirror, resources, gates)
     ▲          local: review, triage, CN mirror fill, release, audit
 xlings         installs gitany for CI and for people; reads what the cases publish
```

1. **One client.** Platform API traffic goes through gitany. `gitany api` is for single-platform
   features. Python and shell read the envelope, never stderr.
2. **A gap is fixed where it lives.** tinyhttps for the wire, gitany for verbs and contract,
   xlings for the client, this repository for policy.
3. **General before specific.** A gitany item needs a second case besides this repository's.
   Policy (which run may publish, which pointer is fresh) stays in the consumer.
4. **A token belongs to a step**, from an environment secret.
5. **Bounded and loud.** Every call has a deadline; every frozen or failed leg raises an alarm.
6. **Same commands on Linux, macOS and Windows**, in CI and on a desk.
7. **Pinned.** The tool that receives tokens is pinned by version and digest.

---

## 2. Where things stand

### 2.1 gitany issue ledger (all ten issues)

| # | State | Subject | Class | On 2026.12.3.5 |
|---|---|---|---|---|
| 3 | closed | `search` read GitHub's object as a list | platform fact | fixed (#4) |
| 6 | closed | e2e read the developer's own config | own pipeline | fixed (#5) |
| 7 | closed | records had no labels, body, head sha | surface gap | fixed (#8) |
| 9 | closed | merge method, issue labels, release target, dispatch inputs | surface gap | fixed (#10) |
| 11 | closed | release job deleted its own artifacts | own pipeline | fixed (#12) |
| 13 | **open** | draft release not readable by tag | platform fact | shipped in 3.4; not verified here |
| 15 | **open** | review surface | surface gap | shipped in 3.4; *verified* (`pr files`, `pr reviews`, the five fields) |
| 16 | **open** | replace an overwrite-by-design asset | surface gap | `asset upload --replace` shipped in 3.4; a real replace not run |
| 14 | **open** | release-asset download fails on some hosts | transport | still reproduces; now a stall |
| 20 | **open** | summary: G1–G6 | transport, surface, config | filed today |

What it says:

- Five of ten are surface gaps found by a real task. Each time the consumer fell back to `api`
  and a field followed. The typed surface trails its users one request at a time.
- Transport is the only class with nothing closed, and the one that costs the most: a missing
  field costs one `api` call, a stall costs a job.
- Releases outran the tracker: five releases in 23 hours; 3.4 answered #13, #15, #16 and left
  them open; 3.4 dropped `pr.user` and 3.5 restored it.

### 2.2 Findings since gitany#20

| Id | Finding | Basis |
|---|---|---|
| N1 | Bodies are whole-buffered; `net::max_body_bytes` is 256 MiB for upload and download. `xlings-res` has 11 larger assets (`llvm` 7, `gcc` 3, `android-ndk` 1; largest 704 MiB), published before the gitany publisher. | from source; sizes verified |
| N2 | `--dry-run` plans a 300 MiB upload without mentioning the cap. | verified |
| N3 | `[http] timeout` (default 300) is the *per-read* timeout; with 3 retries one GET can wait 20 minutes. `0` selects tinyhttps's own 60 s. | from source; matches G1 |
| N4 | `run list` returns `duration_s: null` for every completed GitHub run. | verified |
| N5 | `GITANY_TOKEN_GITHUB` alone yields account `env:github`, default for its platform, in a home with no config. gitany treats a set `CI` variable as `--ci`. | verified; from source |
| N6 | "Listing stops at 30" is `defaults.limit = 30`; `-L 0` pages to the end. | verified |
| N7 | The Windows OpenKal image reads no root store (the remedy says to set `SSL_CERT_FILE`); the xim recipe sets none. | from source; not run on Windows |
| N8 | Start-up through the okrun loader is under 10 ms and 7 MB. | verified |
| N9 | tinyhttps already has `download_to_file` (streams to disk, progress, cancel), stop tokens and socket deadlines. A request body is a `std::string`: a streamed *upload* needs a tinyhttps change. | from source |
| N10 | **The read timeout does not bound a stall inside a TLS record.** tinyhttps polls with `readTimeoutMs` before a read, but once bytes have arrived mbedtls completes the record through `bio_recv`, which calls a blocking `recv` with no wait unless a stop token or handshake deadline is set. Against a local server that stops mid-record with the connection open, gitany with `[http] timeout = 5` was still waiting after 60 s, in `kal_stream_read`; a native tinyhttps 0.3.6 client (glibc, no OpenKal) with `readTimeoutMs = 5000` was still waiting after 40 s. Both give up at 5.1 s when no byte arrives at all. So it is tinyhttps's, on every system; OpenKal only names the call. No tinyhttps issue covers it (#25 bounded the handshake only). | verified, both runtimes |
| N11 | `mirror` hashes whatever the download answers: a 404 JSON body became "sha256 mismatch" (exit 6) instead of a failed download. | verified (2.4) |

### 2.3 xim-pkgindex CI today

- 38 workflows. gitany: 6 workflows, 4 tools. `gh`: 16 files (8 workflows, 4 scripts, 4 tools).
  `urllib` with a token: `check_repo_security.py`, `xim_index_rolling.py`. `git` over HTTPS with
  an askpass helper: `push_index_pointers.sh`.
- `tools/gitany_client.py` passes no `timeout=` to `subprocess.run`. A stalled gitany holds the
  job until its own limit (240 minutes for `mirror-publish`).
- `push_index_pointers.sh` returns 0 on "clone failed (skip)" and "push failed (non-blocking)".
  `release-train` and `publish-sub-indexes` both write the combined pointer from different
  concurrency groups, so one can lose its update to the other without a failed job.
- `gh release upload --clobber` deletes and re-creates the rolling artifact on every scheduled
  run of an unchanged HEAD (`xim-index-93717998.tar.gz` was re-created by the 09:28 UTC cron).
  A short absence each day, for bytes that did not change.

| Measure | Value |
|---|---|
| Release-train runs / failed | 18 / 8 (several from the migration; fixed by #1902, #1903) |
| Main CI, median of last 12 push runs | 163 s |
| Train steps: `setup-xlings` / `setup-gitany` / build + publish index | 7 s / 3 s / 9 s |
| Train: site generation | 197 s |
| Push to train-complete, 7 commits | 73–523 s, median 267 s |
| Worst case for one stalled read | 20 min |
| CN pointer lag | since 2026-12-03 01:24 UTC, growing, no alarm |

### 2.4 The incident and the frozen CN index

#1293's tracking issue received a GitCode error body that quoted a request URL with
`?access_token=…` (≤ 2026-11-30). #1688 reported it. #1881 added `tools/redact.py`, removed
`xpkg-mirror.yml` and froze the GitCode index legs. #1882 moved publishing to gitany. The
secret was replaced on 2026-12-03 14:59 UTC. #1889 added token-check, the security audit, SHA
pinning and a main-only branch policy on three environments. Checked: #1293's body and its 27
retained revisions hold no `access_token` value. #1688 is still open.

Root causes, in the order they compound: the provider accepts a token in the query string; a
denylist redactor is always one shape behind; a public, versioned sink was fed free text; one
token served every lane. gitany's contract answers the first two structurally. The last two are
this repository's (5.3 and 6).

State after the settings work of 2026-12-04:

- The five publishing secrets exist as environment secrets and work: `token-check` passed, the
  Gitee sync passed, `mirror-provision` created a GitCode project, and the release train wrote
  to `xlings-res/xim-index` on GitHub with them.
- All three environments allow `main` only (two were re-created while the secrets were added
  and lost the policy; it was restored). A dispatch of `token-check` from a branch was refused:
  "Branch … is not allowed to deploy to xlings-res-publish".
- The repository-level copies are still there, to be deleted after the xim-pkgindex pull
  request (the backup workflow reads one).
- `security-audit.yml` fails with 403 on `actions/permissions`: it wants an admin-capable
  token and reads `XLINGS_RES_TOKEN`, which rightly is not one (R10).

Two defects in the publisher, found by running the re-enable sequence, both needing only
gitany 3.5 to fix:

1. **Per-package mirror:** `tools/xpkg_ci.py mirror` never creates the release before
   `gitany mirror --plan`, so a new version answers 404 on its tag. The first `execute=true`
   run of `mirror-publish.yml` ever (package `chsrc`) failed on it.
2. **GitCode index leg:** the artifact was uploaded to the rolling `latest` release (listed,
   with the right size) but its download answers 404 "path does not exist", at once and a
   quarter of an hour later, while an older asset of the same release downloads. The cause is
   not established. gitany reported it as a digest mismatch (N11), the script stopped before
   the versioned tag, and the flag was set back to `false`. No pointer moved.

Why `xim:gitany` stays at 2026.12.3.3 on a CN machine (*verified*, fresh home, `mirror=CN`):
GitHub's pointer names `93717998`, GitCode's names `464dc9b9`, and `INDEX_GITCODE_ENABLED` is
still `false`. The xlings client reads the regional pointer first and uses GLOBAL only when
that fetch fails (*from source*), so a stale but reachable CN pointer wins. No package change
can fix it.

---

## 3. Decisions

### D1. The legacy release-asset pointer: **freeze it**

Evidence:

- The current xlings client reads pointers only from the repository file
  `xim-index-pointers.json`; its source has no reader for `xim-index[-name]-latest.json`
  (*from source*, `indexfetch.cpp`). Only clients older than 0.4.54 read the asset, and the
  index's floor is `2026.10.10.2`.
- The three sub-index pointer assets have not been rewritten since 2026-11-22 and show 0
  downloads in those 12 days (*verified*). They are already frozen in practice.
- A client that old falls back to `git clone` when the artifact is gone (*from source*).

| Angle | Freeze | Keep updating with `--replace` |
|---|---|---|
| Architecture | every release asset is immutable; the repository file is the only pointer | one mutable asset remains by design |
| Generality | gitany needs no plan-level replace; `--replace` stays a general, explicit verb | pushes a consumer-specific need into `mirror --plan` |
| Simplicity | two calls and a function deleted; no scratch-release proof | a second write path to keep proven |
| Stability | no delete-then-upload window; old clients get a fixed index rather than recipes written for a newer client | a window on every publish |
| Function | supported clients unaffected | same |

How: stop writing the asset and leave the last copy. The freeze makes `download_count`
meaningful (a clobber resets it); if it is still 0 after 30 days, delete the four assets.
Reversible: resuming is one `asset upload --replace`.

### D2. `file get | put` in gitany: **yes, minimal**

Evidence: `GET …/contents/{path}` answers the same shape on GitHub and GitCode, with `sha` and
base64 `content` (*verified* on `xlings-res/xim-index`). The write is not probed.

| Angle | Assessment |
|---|---|
| Architecture | It is the platforms' contents API, not git transport, which stays a non-goal. It passes gitany's own promotion test: four platforms have the endpoint; scripts consume the result. Without it the fourth token holder (`git` over HTTPS) stays and "one client" is not true. |
| Generality | The general case is "a release updates a small manifest in another repository": a package recipe, a tap or bucket entry, a pointer. With `branch create` and `pr create` already there, `file put --branch` completes that flow with no clone. gitany's own release needs it to bump its xim recipe. |
| Simplicity | For this repository: clone, askpass, commit and push become get, merge, put. |
| Stability | `--expect-sha` is compare-and-swap. It closes the lost update between the two pointer writers (2.3), which a blocking `git push` only turns into a failure. |
| Function | New capability, small. |

Shape, kept narrow: `file get PATH [--ref R]` and `file put PATH --from FILE -m MSG
[--branch B] [--expect-sha SHA]`. One file, one commit. Without `--expect-sha` a put is
create-only (same content is `unchanged`, different content is a conflict, exit 8), matching
gitany's rule that a create never modifies. No delete, no tree, no multi-file commit.
Condition: the GitCode and Gitee writes are probed on a scratch repository in the gitany pull
request; a platform that fails the probe is declared `unsupported` with its reason, and this
repository keeps a blocking `git push` with a retry for that platform only.

### D3. The new findings and the three shipped issues: **one comment on gitany#20, one proposal issue; the gitany pull request closes them**

- The defects N1–N4 and N7 go into one comment on #20, not five issues. They were found in the
  same work and are the same kind as G1–G6.
- gitany's rule is "an issue first", and a proposal must carry the platform behaviour it
  claims, measured. The new nouns and flows (`file`, `run download`, `run watch`,
  `mirror --verify`, anonymous reads, `self doctor`) therefore get one proposal issue with
  their probe transcripts, starting with the contents read on two platforms.
- #13, #15 and #16 are closed by the gitany pull request (`Closes #13 #14 #15 #16 #20` and the
  proposal issue) with an e2e case for each, so a release closing what it ships becomes the
  mechanism rather than a reminder. #15 is verified today and can be closed at once. #16's
  questions are answered by the 3.4 notes (back up, re-list, delete, upload, verify, restore on
  failure), `mirror` already honours a per-asset `"replace"` (gitany#17), and D1 removes this
  repository's need for either.

### D4. gitany#20's reference to the old file name: **do not edit; link by permalink in the D3 comment**

An edit keeps the old text in the history and gains nothing while the document is uncommitted
under either name. Once this document is the first commit of the xim-pkgindex branch, the D3
comment carries a commit-pinned link, which survives later renames. One outward action serves
D3 and D4.

---

## 4. gitany next release: the scripted profile (*proposed*)

"Scripted" means every non-interactive use: CI, shell scripts, agents, and a person piping
output. One pull request, one release.

### 4.1 Scenarios the release must serve

| # | Scenario | Kind | Today | Needs |
|---|---|---|---|---|
| S1 | Publish an index to two platforms and write its pointer | CI | two clients, about nine invocations, non-blocking pointer | V6, V7, V8 |
| S2 | Publish or mirror a 700 MiB asset | CI, local | refused at 256 MiB | T2 |
| S3 | Fill GitCode from a CN machine and check it by content | local | hand loops; download stalls | T2, T3, V7 |
| S4 | Gate "this commit passed CI on push to main, in this repository" | CI | `api` fallback | V4 |
| S5 | Publish the artifacts of earlier runs | CI | `gh run download` | V1 |
| S6 | Dispatch a workflow and wait for it | CI, local | hand-written polling | V5 |
| S7 | Read an issue; list issues by label | local, CI | stalls for minutes; no label filter | T1, V3 |
| S8 | Review and merge fifty pull requests | local | served since 3.4 | profile test |
| S9 | First command in a fresh home, on any system | local, CI | "which platform"; no roots on Windows | U2–U5 |
| S10 | Check a release's mirror parity without a token | local, CI watch | not possible | U2, V7 |
| S11 | Bump a downstream manifest after a release | CI, local | clone, push, `gh pr` | V8 |

### 4.2 Transport

- **T1 Deadlines.** Idle read 30 s by default (connect stays 10 s). A whole-command bound,
  `--timeout` / `GITANY_TIMEOUT`, unset by default so a large transfer on a slow link is not
  cut; under `CI` it defaults to 120 s for verbs that move no file. Every `[http]` key gets an
  environment name. A bound that fires answers `error.kind = "timeout"` under exit 5. The idle
  bound is only real once tinyhttps waits before every `recv` (N10, 7.1); until then gitany
  can enforce the whole-command bound through the stop token. A failed download is a remote
  error, never a digest mismatch (N11). Closes G1, N3, N10, N11.
- **T2 Streaming.** Download through tinyhttps `download_to_file`, hashing as bytes arrive,
  resumable with `Range`. Upload from the file, which needs the tinyhttps change in 7.1. The
  cap goes; `--dry-run` states a platform limit it knows. Closes N1, N2.
- **T3 The credential-free hop.** Diagnose #14 on the streaming path (it is a different code
  path from the one that fails); print the address tried under `-v`; an e2e case with a fake
  that black-holes one address family.
- **T4 Binary `api` answers.** Follow a 302 to a location outside the account's hosts without
  the credential.

### 4.3 Verbs and fields

- **V1** `run download <id> [-n NAME…] [-D DIR]`; `artifact` gains `id`, `digest`, `expired`.
- **V2** `release get --latest`: the platform's notion of latest, not a tag named `latest`.
- **V3** `issue list --label`, `run list --event`.
- **V4** `run` carries `event`, `head_repo`, `workflow_path`, `attempt`, and a real
  `duration_s`. Facts only; the provenance policy stays with the consumer.
- **V5** `run watch`: designed in gitany's architecture document, not built.
- **V6** `mirror --json` answers one record per asset: `uploaded | unchanged | conflict |
  failed`, with `error.kind` and `http`.
- **V7** `mirror --verify`: a read-only run of a plan (existence and digest), with the retry for
  a stale CDN object inside the tool.
- **V8** `file get | put` (D2).

### 4.4 Experience, on every system

- **U1** `config list` reports `default` for a built-in value.
- **U2** Anonymous reads of public repositories, explicit (`--anonymous`), recorded in
  `meta.degradations` with the unauthenticated rate limit.
- **U3** The no-account and no-platform errors name the shortest remedy, including
  `GITANY_TOKEN_<PLATFORM>`.
- **U4** `gitany self doctor`: version, home, account names, proxy, root store, and a timed
  reach of each platform host.
- **U5** Roots on Windows: the first command must work after `xlings install gitany`. The fix
  goes to the layer that owns the root store (4.6); gitany reports the store in `doctor`.

### 4.5 Contract and process

- **C1 The profile is gitany's own.** `docs/profile.md` lists the verbs, fields and exit codes
  guaranteed for scripted use, built from the scenarios above, and one test walks it against
  the fake platform. It names no consumer. A consumer keeps its own dry-run list downstream
  (5.5).
- **C2** A schema-diff test fails when a `gitany.v1` field disappears.
- **C3** Release notes name the issues a release closes; the pull request closes them.
- **C4** gitany releases itself with the previous gitany.

### 4.6 Left out, and why

- **Plan-level replace** (third option of #16): already there since 3.4 (gitany#17), and its
  only case here, the legacy pointer, is removed by D1. Nothing to add.
- **U5 inside gitany**, if a Windows run shows the root store belongs to tinyhttps
  (`ca_bundle`) or to the OpenKal image: gitany's rules forbid platform code in `src/`, so the
  fix goes to the layer that owns it and gitany only reports it in `doctor`.
- **`--log-format github`**: one CI vendor's format; the envelope already carries the fields a
  wrapper needs.
- **A consumer-named conformance file** in gitany: replaced by C1.
- Git transport, GraphQL, other tools' credential files, a response cache: non-goals as before.

---

## 5. xim-pkgindex CI on gitany (*proposed*)

### 5.1 Lanes

| Lane | Secrets | Workflows | Client use |
|---|---|---|---|
| Pull request | none | `ci.yml` and the test workflows | reads with `github.token` |
| Release | environment `xlings-res-publish` | `release-train`, `publish-sub-indexes`, `xim-index-rolling-backup` | one plan per publish; pointer |
| Mirror | `xlings-res-publish`, `mirror-provision` | `mirror-publish`, `mirror-provision`, `res-build` (publish job) | plans; repository creation |
| Watch | none, except `token-check` | pointer freshness, `security-audit`, `token-check` | anonymous or `github.token` reads |

### 5.2 `setup-gitany` v2 and step-scoped accounts

```yaml
- uses: ./.github/actions/setup-gitany      # no token inputs
- name: Publish the index
  env:
    GITANY_TOKEN_GITHUB:  ${{ secrets.XLINGS_RES_TOKEN }}   # environment secret
    GITANY_TOKEN_GITCODE: ${{ secrets.GITCODE_TOKEN }}
  run: python3 tools/publish_index.py --version "$VER" --dir build/index
```

The action installs the pinned version, checks the package digest, asserts `gitany --version`,
and exports `GITANY_HOME=$RUNNER_TEMP/gitany` and `GITANY_NO_HISTORY=1`. The pin lives in the
action; `pkgs/g/gitany.lua` and `pkgs/o/okrun.lua` join CODEOWNERS. It runs on all three runner
systems. The recipe itself moves to the new version in its own routine bump (7.3), before this
pull request.

Consequences: no `auth add`; no token at job level; a step that only reads uses
`GITANY_TOKEN_GITHUB: ${{ github.token }}`; `tools/redact.py` adds the two names to
`KNOWN_SECRET_ENV`; targets are always host-qualified.

### 5.3 One client module, structured sinks

- `tools/gitany_client.py` is the only place that spawns a platform client. It gains `api()`,
  `issue_get()`, `issue_list()`, `run_jobs()`, `run_download()`, `workflow_start()`,
  `asset_list()`, `file_get()`, `file_put()`, and a `timeout=` on every call.
- Scripts that call `gh` or `urllib` import it.
- A static test forbids `gh `, `api.github.com`, and a publishing secret outside a step or
  outside an environment, so the migration cannot regress.
- Automation writes into an issue or comment only envelope fields: package, step,
  `error.kind`, `error.http`, provider code, trace id, run link. No remote body.

### 5.4 Publishing the index

1. **Artifact:** a plain ensured upload. Same name and digest is `unchanged`, so a scheduled
   run of an unchanged HEAD writes nothing.
2. **Legacy pointer:** frozen (D1).
3. **One plan** lists both platforms and both tags; `mirror --plan` runs them in parallel, each
   account on its own budget. A frozen leg is a plan without that platform plus `frozen_since`
   in the pointer.
4. **Pointer:** `file get`, merge, `file put --expect-sha`, retry on conflict, fail the job
   otherwise.
5. The publisher moves from bash with heredocs to Python on `gitany_client`, so the same
   command runs from a maintainer's machine against a scratch repository (`--github-repo`,
   `--gitcode-repo` already exist). That local run is the pre-merge rehearsal (7.6).

### 5.5 `gh` to gitany

| Where | Today | On the profile release |
|---|---|---|
| `release-train`, `publish-sub-indexes` | `gh api …/releases/latest --jq` with the release PAT | `release get --latest` with `github.token` |
| `ci-verified-source.py` | `gh api …/runs?head_sha=` | `run list --workflow ci.yml --sha S --event push` and V4 fields |
| `ci.yml` gate, `ci-required.py` | `gh api …/jobs --paginate --slurp` | `run jobs ID -L 0` (*verified* on 3.5, 25 jobs) |
| `xpkgindex-update-request.yml`, `autoupdate-dispatch.py` | `gh workflow run`, `gh api … dispatches` | `workflow start` (dry-run *verified* on 3.5), `run watch` |
| `autoupdate-state.py`, `check_repo_security.py` | `gh api`, `urllib` | `gitany_client.api()` (single-platform settings) |
| `xim-index-rolling-backup.yml`, `xim_index_rolling.py` | `gh api`, `urllib` | `asset list -L 0`, `asset delete` |
| `mirror_backlog.py`, `xpkg_mirror_queue.py` | `gh issue view`, `gh issue list` | `issue get`, `issue list --label` |
| `publish_xim_index.sh` | `gh release upload --clobber` ×2 | 5.4 |
| `res-build`, `luban-agent-workspace`, `native-binary-hosts`, `res/publish.py` | `gh run download` | `run download` |
| `native-binary-hosts.yml` | `gh release view`, `gh release download` | `release get --latest`, `asset download` |

The right-hand column, as `--dry-run`, is this repository's own conformance list. It runs in
`ci-tools.yml` against the pinned version with a dummy token (a dry-run needs no network) and
gates a pin bump.

`res-build`'s `publish_runs` checks each source run before downloading: workflow path
`res-build.yml`, branch `main`, conclusion `success`, this repository, head an ancestor of
`origin/main`.

### 5.6 Reliability and time

- **Bounds:** 30 s idle and 2 retries make the worst read 90 s; the Python `timeout=` is the
  outer bound.
- **One rerun of the idempotent whole:** a plan is ensure-by-digest, so a failed publish step
  reruns as it is, once, on `timeout` or `remote`; never on `conflict`, `auth` or `verify`.
- **Freshness alarm**, scheduled, no secret: GitCode's `index_version` differs from GitHub's
  for more than 6 hours; or GitHub's does not contain the last commit on main that touches the
  index scope (the `INDEX` list in `ci-publication-scope.py`) after 30 minutes. A commit
  outside that scope does not publish and must not alarm.
- **The index scope reaches back to the published commit.** A main-CI run decides what to
  publish from the diff between the commit the published index was built from (the pointer's
  `source_commit`) and its own head, not from its own commit alone. A commit whose main CI
  failed publishes nothing; without this, the next green commit that touched only a test file
  would report no index change and leave the earlier ones unpublished until the 18:00 UTC
  catch-up (2026-12-05: 28 commits, after a plow test teardown failed). An unreadable pointer
  or a published commit that is not an ancestor of head falls back to the commit's own diff.
  The site keeps the commit's own diff.
- **Tell users:** the pointer carries `frozen_since`; xlings prints it with the `mirror=CN`
  index line (7.4, an xlings feature request).
- **Nothing needs speeding up.** Set-up is 10 s, the index leg 9 s, and the site runs after the
  index. The gain is failures avoided: each failed train delays the index until the next push
  or the 18:00 UTC catch-up.

### 5.7 Cross-platform proof

`tests/g/test_gitany.py` gains macOS and Windows legs for install and one TLS request; that
is a package test and belongs to the recipe bump (7.3). A `ci-tools.yml` smoke runs
`setup-gitany` and one authenticated read on each runner system.

---

## 6. Security residuals

Threat model: a writer account or a merged pull request; fork pull requests never see secrets.

| Id | Sev | Finding | Proposal |
|---|---|---|---|
| R1 | high | *Settings done 2026-12-04 (2.4); the code part remains.* All five secrets were repository-level; the three environments held none. The branch policy only stops jobs that declare `environment:`. `xim-index-rolling-backup.yml` reads `XLINGS_RES_TOKEN` with no environment and accepts dispatch on any ref. | Environment secrets; delete the repository copies; the backup job joins `xlings-res-publish`; the static test of 5.3. `GITEE_TOKEN` and `XPKG_BOT_TOKEN` are referenced by no workflow on main: delete if unused. |
| R2 | high | The GitCode freeze failed open and silent; the pointer push swallows failures. | Re-enable now (7.5); 5.4.4; 5.6. |
| R3 | medium | Tokens at job level in `release-train`, `publish-sub-indexes`, `token-check`. | 5.2. |
| R4 | medium | The binary that receives both tokens follows the branch's recipe. | 5.2. |
| R5 | medium | `res-build` publishes artifacts from any run id. | 5.5, last paragraph. |
| R6 | medium | Free text reaches public, versioned sinks. | 5.3, last bullet. |
| R7 | low-medium | One GitCode token provisions and publishes; `XLINGS_RES_TOKEN` is a long-lived PAT. | Separate tokens per environment; a GitHub App installation token for `xlings-res`; rotate GitCode every 90 days, recorded by `token-check`. |
| R8 | low | `mirror-provision` has no reviewer. | Require one. |
| R10 | low | `security-audit.yml` needs an admin-capable token and reads the publishing PAT, which answers 403. Its weekly run fails. | A read-only settings token of its own, in its own environment; the publishing PAT stays without admin rights. |
| R9 | low | Incident loose ends. | Delete the removed workflow's logs from the exposure window; record the GitCode audit-log review and close #1688; confirm the stray asset `rolling-9bb-now.tar.gz`. |

---

## 7. Delivery: one implementation pull request per repository

### 7.1 The three pull requests

| Order | Repository | One pull request | Depends on |
|---|---|---|---|
| 1 | tinyhttps | The read timeout bounds every `recv` (N10), with a test that cuts a TLS record; and a request body read from a source of known length, so a client can stream an upload. | — |
| 2 | gitany | The profile release (section 4), in the commit order below. | 1, for the upload half of T2 |
| 3 | xim-pkgindex | CI on the profile release (section 5), with this document as its first commit. | 2 released, and its recipe bumped (7.3) |

gitany's commit order, most needed first, so a cut leaves a usable release:

1. T1 deadlines, U1, U3.
2. Streaming download, T3, T4, V1 `run download`.
3. V2–V4 fields and filters; V5 `run watch`.
4. Streaming upload (after the tinyhttps release); the size cap removed.
5. V6, V7 `mirror` results and `--verify`.
6. V8 `file get | put` with its write probes.
7. U2, U4.
8. C1–C4: the profile document and its test, the schema-diff test, release notes.

xim-pkgindex's commit order (the pull request is squash-merged, so the order serves review and
the cut line, not history):

1. This document.
2. `gitany_client.py`: `timeout=`, the new helpers, the structured error record; tests.
3. `setup-gitany` v2 with its pin and digest, CODEOWNERS, the redact names.
4. Workflows: step-scoped tokens; an environment on every job that names a publishing secret.
5. The Python publisher: one plan, frozen legacy pointer, pointer by `file put`. It fixes the
   two defects of 2.4 (the mirror lane creates its release; the GitCode index leg is diagnosed
   and publishes to the versioned tag clients read), then the GitCode index is re-enabled.
6. The remaining `gh` and `urllib` call sites; `res-build` source-run validation.
7. Watch and guard: the freshness workflow, the static tests, the conformance dry-run list, the
   three-system smoke; the maintainer skill where its commands change.

### 7.2 Each pull request in its repository's own form

| Rule of the repository | How the pull request meets it |
|---|---|
| **tinyhttps** (no rules file; practice of #19, #23, #27) | |
| Branch `feat/<what>`; title `<version> — <what>` | `feat/request-body-source`, the next 0.3.x (an additive API has been a patch release) |
| The version, its `CHANGELOG.md` entry and a test travel together | `mcpp.toml`, a changelog section linking the pull request, `tests/test_<what>.cpp` on the in-repository TLS test server; `xmake.lua` still builds |
| **gitany** (`AGENTS.md`, the contributing skill, practice of #10, #17) | |
| An issue first; a proposal carries measured platform behaviour | #14 and #20 for the defects; the proposal issue of D3 for the new nouns and flows |
| One concern per pull request | The concern is the release, as in #10 and #17: branch `feat/<version>-scripted-profile`, title `<version>: <themes>` |
| One concern per commit, `<type>(<scope>): <description>` | The eight commits of 7.1 |
| A verb is a catalog row, one row per platform or a refusal with its reason, its skill, tests; it never diffs `core` or `output` | V2, V3, V4 and V8 are row commits. What needs procedure is a separate transport or Flow commit that carries its design: T1–T4, the download hop of V1, V5, V7, and the account selection of U2 |
| A design change edits `.agents/docs/architecture.md` in the same pull request | Catalog (§3.1), anonymous accounts (§6.1), retries and deadlines (§7.4), `run watch` (§7.7), redirects (§8.2) |
| A security invariant has an e2e | T4 and U2: the credential never follows a redirect; an anonymous request carries no header |
| An answer field updates the catalog, `gitany schema` and `docs/contract.md` in both languages | V1, V4, V6; `error.kind = "timeout"` |
| A first-level command has a skill: English, at most 100 lines, examples that run under `--dry-run` | `docs/gitany-skills/gitany-file/SKILL.md`; the `run`, `mirror`, `release`, `issue` and `self` skills updated |
| `.cppm` only; no platform macro or system header | The reason U5 may not be gitany's (4.6) |
| The fake platform answers the measured shape; no case skips; seven CI legs green | Each probe in the proposal issue becomes the fake's shape |
| `mcpp.lock` holds unless the dependency change is the point | The tinyhttps bump commits the lock |
| The version is `mcpp.toml`'s; notes in `docs/release-notes/<version>.md`, both languages; the release is a draft published by hand | Commit 8; the pull request is opened with `gitany pr create` |
| **xim-pkgindex** (`AGENTS.md`, the `pr-workflow` skill, the template) | |
| `.github/**` and `tools/**` change only as maintainer work about them | This is that task; CODEOWNERS routes the review to the maintainer, who merges |
| Branch `<type>/<scope>` from the latest `main`; commits `<type>(<scope>): <description>` | `feat/ci-one-platform-client`, built on the commit that adds this document |
| One concern per pull request | "CI runs on one platform client". The gitany recipe bump is a different concern and a separate pull request (7.3) |
| The template: What, Resources, Environment, Verification, Authorship | Resources: none (no package source changes). Environment: nothing on a user's system. Verification: unit tests, the dry-run list, the three-system smoke, the local rehearsal; *not run*: the publishing lanes, with the risk and the rollback. `Authorship: ai-and-human` |
| Nothing private in descriptions and logs; no `--label` | Checked before posting, as for this document |
| A change that fans out CI is pushed once | The branch is verified locally first; no push to find out |
| Contributors do not merge; maintainers squash | One commit on `main`, so the rollback is one revert |
| Skills are English only | The `xlings-res-maintainer` skill is updated in the same pull request where its commands change |

### 7.3 Routine steps that follow a release, outside the count

These happen for every release of the tools and follow existing practice:

- tinyhttps: the new version is published to the mcpp index before gitany can depend on it.
- gitany: the recipe bump in xim-pkgindex (as #1892), with the macOS and Windows test legs of
  5.7; then the GitCode mirror URL (as #1913) through the mirror lane.

### 7.4 xlings: issues only

xlings is outside this plan: no pull request comes from it. Its two findings are unrelated to
each other, and the reporting rule is one problem per issue, so they are two short issues in
`openxlings/xlings` (searched on 2026-12-04, no duplicate found):

- **X1** (bug, `[xpkg-report]: …`): a local recipe refused for a reserved namespace is listed
  as `unique` by `--list-xpkg`, so `--clear-xpkg stale` keeps it and the warning repeats.
- **X2** (feature request): print the pointer's `frozen_since`, and warn when the regional
  pointer is older than GLOBAL's.

Nothing here waits for them. Until X2 exists, maintainers have the alarm (5.6) and users see
nothing new.

### 7.5 What is not a pull request, and goes first

These need gitany 3.5 only and no merge:

1. Create the publishing secrets as environment secrets (they take precedence in jobs that
   declare the environment). *Done 2026-12-04.* Require a reviewer on `mirror-provision`
   (open).
2. Re-enable the GitCode index with the companion's sequence. *Tried on 2026-12-04 and rolled
   back (2.4): it needs the two publisher fixes, so it now follows commit 5 of the xim-pkgindex
   pull request.* CN users stay on the stale index until then; the cut line of 7.6 is the way
   to shorten that.
3. Post the D3 comment on gitany#20 once this document is pushed; open the proposal issue and
   the two xlings issues after the final confirmation.

After the xim-pkgindex pull request merges: delete the repository-level secrets (the backup
workflow reads one until then), run `token-check`, dispatch the release train, force the
freshness alarm once, do R9.

### 7.6 Gates and rollback

- **tinyhttps:** its CI; the new test.
- **gitany:** its seven CI legs; an e2e case per closed issue; the profile test.
- **xim-pkgindex before merge:** unit tests on a fake gitany; the dry-run list; the three-system
  smoke; one local rehearsal of the publisher against a scratch repository on both platforms.
  The publishing lanes cannot run on the branch (the environments are main-only, by design),
  so the rehearsal is the live proof.
- **xim-pkgindex after merge:** the first train run and both pointers.
- **Rollback:** reverting the one squash commit restores the `gh` paths and the 3.5 pin
  together; the old code runs on 3.5.
- **Cut line:** if the gitany release is not out when the security commits are wanted, the
  xim-pkgindex pull request is cut after its commit 4 with the pin left at 3.5 (commits 2 and 4
  need nothing newer), and the rest follows as a second pull request. This is the contingency,
  not the plan.

### 7.7 Metrics

| Metric | Now | Target |
|---|---|---|
| Files calling `gh` | 16 | 0 |
| Clients that hold a token | 4 | 1 (plus `git` over SSH for the Gitee sync) |
| Repository-level publishing secrets | 5 | 0 |
| Worst case for one stalled read | 20 min | 90 s |
| Release-train failures | 8 of 18 | under 1 in 20, after one rerun |
| CN pointer lag | unbounded, silent | alarm at 6 h |
| Systems where the index proves gitany runs | 1 | 3 |
| Largest asset gitany can publish | 256 MiB | the platform's limit |

---

## 8. Review of the plan

What the review changed in this revision:

| Angle | Finding | Change |
|---|---|---|
| Generality | The first draft put a consumer-named test file, plan-level replace and a GitHub log format into gitany. Each serves one consumer or one vendor. | Replaced by gitany's own profile (C1); the other two dropped (4.6). Every remaining item has a CI and a local scenario (4.1). |
| Generality | "CI profile" described gitany as a CI tool. Half the scenarios are local. | Renamed the scripted profile; the whole-command bound is unset by default so a desk transfer is not cut. |
| Architecture | Streaming was assigned to gitany alone. The download half exists in tinyhttps; the upload half does not. | A tinyhttps pull request added as the first step; gitany's commit order lets the release proceed without it up to commit 3. |
| Architecture | The first draft passed `--ci` everywhere. gitany reads the runner's `CI` variable. | Flag removed from the design. |
| Simplicity | A shared setup-action repository was proposed with one consumer. | Dropped until a second repository needs it. |
| Simplicity | The legacy pointer was to be supported with `--replace` after a scratch proof. | Removed by D1 instead. |
| Stability | The GitHub freshness alarm compared the pointer to main's HEAD, which differs legitimately after a commit outside the index scope. | Scope-aware check (5.6). |
| Stability | Two workflows write the combined pointer with no shared lock. | Compare-and-swap with retry (D2, 5.4.4). |
| Stability | The roadmap had four phases and many pull requests; the high-severity fixes sat behind tool work. | Settings and the CN re-enable moved out of the pull requests and first (7.5). |
| Function | A 256 MiB cap would have blocked the next `llvm`, `gcc` or NDK mirror through the new publisher. | T2, with the metric in 7.7. |
| Conventions | gitany rejects a verb change that diffs `core` or `output`, and wants an issue with measured behaviour before a proposal's code. | Row commits separated from transport and Flow commits; one proposal issue (D3, 7.2). |
| Conventions | xim-pkgindex keeps a recipe bump, its mirror URL and the CI pin as separate pull requests (#1892, #1913, #1923). The draft folded the bump into the CI pull request. | The bump is a routine step outside the count (7.3); the CI pull request has one concern. |
| Conventions | The xlings fixes were a fourth pull request with nothing depending on them, and X1 is unrelated to this design. | Issues only, two, by that repository's one-problem rule (7.4). |
| Function | Plan-level replace was listed as missing. gitany#17 shows `mirror` has honoured it since 3.4. | Corrected (D3, 4.6). |

What remains weak:

- **The gitany pull request is large.** It matches the project's practice (3.3 and 3.4 were
  each one pull request), and the commit order is its mitigation. Commits 1 and 2 carry most of
  the reliability gain.
- **One pull request in xim-pkgindex touches every publishing lane at once**, and those lanes
  cannot be exercised before merge. The local rehearsal and the atomic revert are the
  mitigations; the cut line is the fallback. It also stretches "one concern per pull request";
  the concern is stated as "CI runs on one platform client".
- **Unprobed facts:** the contents write on GitCode and Gitee (D2), a draft release read (#13),
  a real `--replace`, and gitany on Windows (N7, including which layer owns the root store).
  Each is assigned to a commit or a routine step that must prove it.
- **One client is one point of failure**, written by the same maintainer in the last two days.
  The pin, the digest, the dry-run gate and the single revert bound it; `gh` remains on the
  runner as a break-glass, used by nothing.
- **xlings is issues only**, so the CN staleness line for users may lag the alarm for
  maintainers.
- **The count is three pull requests plus routine steps**, not three in total: each tool
  release still needs its index entry (7.3). Folding those in would break each repository's
  one-concern rule.

---

## 9. Implementation record

### 9.1 What was released

| Repository | Change | State |
|---|---|---|
| tinyhttps | 0.3.7: the idle bound on every `recv` and `send` (N10), a request body from a source of known length | released, in the mcpp index |
| gitany | 2026.12.4.1: sections 4.2 to 4.5 (T1–T4, V1–V8, U1–U4, C1–C4) | released; GitCode mirror at `xlings-res-1/gitany` |
| xim-pkgindex | section 5 on 2026.12.4.1, and the recipe | this pull request |

### 9.2 Differences from the design

- **GitCode's index leg publishes the archive tag only.** Its rolling release `latest` lists 1427
  assets and serves almost none of them: 11 of 12 sampled downloads answer 404 "path does not
  exist", including the artifact the re-enable attempt uploaded, while the archive releases
  (`v<version>`) serve. A client reads the archive first, so GitCode's rolling release is left
  as it is. This is defect 2 of 2.4; the earlier publisher uploaded to the rolling release
  first and stopped there.
- **Defect 1 had two causes.** The mirror lane created no release, and a release that gitany
  created from a plan had no name, which GitCode answers with 400. Both are fixed: the plan
  ensures each release, and gitany names a release after its tag.
- **gh remains in two places, each named by the static test.** The two xlings installation
  tests (`native-binary-hosts`, `luban-agent-workspace`) install xlings into the runner's home;
  installing gitany through xlings first would change the system under test.
  `xim_index_rolling.py backup` keeps its `urllib` transfers; its trim, used on every publish,
  is on gitany. The updater's state store and its CI dispatch moved in a follow-up pull request
  (9.4); the updater itself (`openxlings/xpkgindex-update`) still proposes through `gh`, which is
  that repository's change.
- **The recipe bump is in this pull request.** The pin and the recipe must name the same
  version (the static test checks it), and the goal for this work was one pull request per
  repository.

### 9.3 Facts measured while building

- GitCode refuses a release create without notes and without a name (400 for each); it refuses
  an edit without a name ("name must not be empty").
- gitany's asset lookup read the first page only (30); an asset past it was taken for absent and
  an ensured upload sent it again. That is the "listing stops at 30" of 2.3; fixed in gitany.
- On GitCode, which states no asset digest, an ensured upload of the same bytes was a conflict
  (8); gitany now reads the bytes. A private GitCode release's asset cannot be read back without
  a credential (403): the mirror repositories are public, a scratch repository must be too.
- The publisher was rehearsed against scratch repositories on both platforms: a fresh version
  (every step `uploaded`), the same version again (every step `unchanged`), and the pointer
  created, left `unchanged`, then `updated` at the sha it was read.

### 9.4 Follow-up: the updater's state store and CI dispatch

`autoupdate-state.py` and `autoupdate-dispatch.py` reach GitHub through `gitany_client`; the
three steps that run them (scan, propose, persist of `xpkgindex-update.yml`) install the pin with
`setup-xlings` and `setup-gitany` and name `GITANY_TOKEN_GITHUB`. The updater's own steps keep
`GH_TOKEN`.

- **State.** `file get --ref auto/update-state` reads `state.json` with its blob sha; `file put
  --branch --expect-sha` writes it only while it is at that sha, and without a sha only creates
  it. A read whose text does not hash to the stated sha is refused: GitHub's contents API serves
  a file over 1 MB with its sha and without its bytes, and gitany 2026.12.4.1 reports such a
  file as empty. The live file is 95 KB.
- **Dispatch.** The pull request is read with `api` (gitany's `pr get` states neither the base
  commit nor the head's repository, and the dispatch checks both); the runs with `run list`,
  whose phases (`queued`, `running`, `done`) replace GitHub's status words; `run cancel` and
  `workflow start` carry `--yes`.
- **A defect of #1980.** gitany counts `workflow start` as destructive and refuses it off a
  terminal without `--yes` (exit 2, before any request). #1980 moved
  `xpkgindex-update-request.yml` from `gh workflow run` to `workflow start` without it, so the
  next relayed request would have failed; none arrived in between (the last ran on 2026-11-14).
  A static test now requires `--yes` on each of gitany's twelve destructive verbs in workflows
  and in `gitany_client`.
- **Verified against GitHub.** `load` read the production state (blob `2899a4f`, 39 queued). On a
  scratch repository, `save` created the branch and wrote the production state as the same blob
  `2899a4f` (the serialisation is unchanged, so the first save after the switch is `unchanged`),
  a second save was `unchanged`, and a stale writer was refused. The dispatch, run on three past
  updater pull requests with cancel and start recorded instead of sent, found each head
  dispatched; with `--retry-failed` it chose the one head whose CI had failed.
- **Observed, outside this change.** The updater's `propose` ended 18 of 20 proposals of the
  2026-12-04 run with "PR base advanced since discovery; regenerate the plan" and exits 1 on any
  such outcome, so its runs fail every few days and dispatch nothing.

---

## Appendix A. The `subos:luban-*` warnings

```text
[warn] subos:luban-core (<home>/data/xim-pkgindex-local/pkgs/l/luban-core.lua) is not taken:
       the namespace 'subos' is index 'xim''s own
```

Seven frozen Luban recipes (`namespace = "subos"`) were added to a personal home with
`xlings config --add-xpkg` during a review on 2026-12-03. `subos` is in `index-compat.json`
`namespaces.reserved`, so the catalog refuses a local recipe that claims it and warns on every
rebuild. The files are byte-identical to the index's copies. Fix in that home: confirm with
`xlings config --list-xpkg`, then `xlings config --clear-xpkg all`. `--clear-xpkg stale` does
not remove them, because `--list-xpkg` calls them `unique` (X1).

## Appendix B. Tool findings

- Filed: G1–G6 and the #14/#16 status as
  [gitany#20](https://github.com/Sunrisepeak/gitany/issues/20); the proposal as gitany#21; N10 as
  tinyhttps#28. All are closed by the releases of 9.1.
- Posted per D3: N1–N4 and N7 as a comment on gitany#20. Still to post: N11 there; N10 as a
  tinyhttps issue with its reproduction; then the gitany proposal issue.
- gitany 2026.12.4.1, met in 9.4, not filed: `file get` reports a GitHub file over 1 MB as
  empty with its true sha; `pr get` states neither the base commit nor the head's repository; a
  search hit's `repo` reads null though GitHub states it.
- xlings 2026.11.23.1: X1 and X2 as two issues (7.4). Also observed in a fresh `XLINGS_HOME`:
  shims are not built until `xlings self init`, and gitany's home is not isolated by
  `XLINGS_HOME` (set `GITANY_HOME` when testing).
