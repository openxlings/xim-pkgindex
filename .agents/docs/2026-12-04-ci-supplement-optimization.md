# CI supplement: token readiness, D7c, mirror backlog, release cleanup

Status: proposed in one PR; settings remain manual approvals.
Base: `6b300b3b` (post #1882/#1884/#1885/#1886/#1887/#1888).

## 1. Token rotation evidence

The GitCode secret was updated at `2026-12-03T14:59:18Z`; the old token value
is gone from this repository. `XLINGS_RES_TOKEN` still carries its
`2026-07-01T12:50:13Z` timestamp; it is the GitHub-side PAT, was not the leaked
GitCode credential, and remains valid.

`token-check.yml` verifies the current values without writing:

1. `gitany auth add ... --verify` for GitHub and GitCode;
2. `gitany repo get` for `xlings-res/xim-index` on both hosts.

It cannot prove the old token's revocation, because proving that requires the
old value. That is asserted by the maintainer and visible in the provider's
token list; the workflow only proves the replacement works.

## 2. GitCode enablement

`INDEX_GITCODE_ENABLED` remains `false`. Required sequence:

1. Run `Token readiness` (manual) and confirm both accounts.
2. Run `mirror-publish` with `execute=false` (and `gitcode=true`) for one
   small batch; inspect the plan and GitCode project resolution.
3. Run the same batch with `execute=true`; verify both release asset sets and
   the mirror pointer.
4. Only then set the repository variable `INDEX_GITCODE_ENABLED=true` and let
   `release-train` include the GitCode index leg.

The supplement adds a GitHub-only escape hatch so the pilot cannot block the
GitHub lane: `mirror-publish` and `mirror-provision` gain a `gitcode` input
(default `true`), and `xpkg_ci.py mirror`/`ensure-repo` gain `--skip-gitcode`.

## 3. D7c repository settings

These are not file changes. The runnable audit is
`tools/check_repo_security.py` and `security-audit.yml` (manual + weekly).
Before applying (2026-12-04) the audit reported:

```text
MISSING  secret_scanning: secret_scanning=disabled
MISSING  secret_scanning_push_protection: push_protection=disabled
MISSING  sha_pinning_required: sha_pinning_required=False
MISSING  publish_environment_main_branch_policy: branch_policy_rules=0
```

The first three settings were applied manually on 2026-12-04; the audit now
reports all six checks as `ok` (three settings + three environment policies). The commands used were:

```bash
gh api -X PATCH repos/openxlings/xim-pkgindex \
  -f 'security_and_analysis[secret_scanning][status]=enabled' \
  -f 'security_and_analysis[secret_scanning_push_protection][status]=enabled'
gh api -X PATCH repos/openxlings/xim-pkgindex/actions/permissions \
  -f sha_pinning_required=true
```

`zizmor` is intentionally advisory in this supplement: the current baseline
must be measured before making it required. Add `zizmor==1.33.1` (pinned) as an
advisory job, then promote it to required once its findings are zero. The
settings audit and SHA pinning enforcement are independent of that promotion.

## 4. Publish environment branch policy

`xlings-res-publish` currently has no protection rules. Make it main-only:

```bash
gh api -X PUT repos/openxlings/xim-pkgindex/environments/xlings-res-publish \
  -f 'deployment_branch_policy[protected_branches]=false' \
  -f 'deployment_branch_policy[custom_branch_policies]=true'
gh api -X POST repos/openxlings/xim-pkgindex/environments/xlings-res-publish/deployment-branch-policies \
  -f name=main -f type=branch
```

The policy was applied manually on 2026-12-04 to all three secret-bearing
environments: `xlings-res-publish`, `mirror-provision` and `gitee-mirror`.
Each now has a `branch_policy` and exactly one allowed branch, `main`.
`security-audit.yml` checks all three environments, including the `main`
branch name in each deployment branch policy. `mirror-provision` stays
separate because repo-create scope must not be granted to release publishers.

## 5. #1293 backlog (34 packages)

`tools/mirror_backlog.py` reads the tracking issue's hidden state block and
prints the exact `mirror-provision`/`mirror-publish` input:

```bash
python3 tools/mirror_backlog.py --issue 1293
# babashka beszel ... webhook (34)
python3 tools/mirror_backlog.py --issue 1293 --json
```

Recommended batch order:

1. `mirror-provision` with the printed list (`gitcode` per the enablement step);
2. `mirror-publish` `execute=false` for the same list;
3. `mirror-publish` `execute=true` in small batches;
4. `xpkg_mirror_queue.py record` after the batch so #1293 only keeps real failures.

The tool validates that each recipe still declares `ci = { mirror = true }`
before handing it to a write workflow.

## 6. Release cleanup decisions

- `publish-sub-indexes.yml` stays manual. The sub-index repos are external;
  this repository cannot detect their changes, so an automatic train would
  republish unrelated content on every main commit. The shared pointer
  serialization group is already in place.
- `xpkgindex-update-request.yml` stays as a relay. A project release token has
  Contents: write but not Actions: write; the relay converts
  `repository_dispatch` into one `workflow_dispatch` for the default branch.
  This is a permission boundary, not duplication.
- `gitany#16` remains the only true `gitany` replacement gap: the rolling
  pointer still uses `gh release upload --clobber`. Keep it until `gitany`
  exposes an explicit replace; the index artifact itself is version-unique and
  already uses `gitany`.

## Scope of this PR

- `token-check.yml` (manual verification)
- `security-audit.yml` + `tools/check_repo_security.py`
- `tools/mirror_backlog.py`
- GitHub-only mirror switch in `xpkg_ci.py` and the two mirror workflows
- tests and this document
- repository settings are applied manually, outside this PR; the PR only adds
  the audit/workflow code and the runbook
