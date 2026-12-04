#!/usr/bin/env python3
"""Scheduled/manual publication must not bypass the same main CI source gate.

The runs come from `gitany run list` (GITANY_TOKEN_GITHUB in the step), whose
run states its head (`sha`, `branch`), its trigger (`event`), the repository its
head lives in (`head_repo`), and a status folded to `queued | running | done`.
"""
import argparse
import json
import re
import subprocess


def verified(run, repository, sha):
    return (run.get('sha') == sha and run.get('branch') == 'main'
            and run.get('event') == 'push' and run.get('status') == 'done'
            and run.get('conclusion') == 'success'
            and run.get('head_repo') == repository)


if __name__ == '__main__':
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--repository', required=True)
    args = ap.parse_args()
    if not re.fullmatch(r'[\w.-]+/[\w.-]+', args.repository):
        raise ValueError('invalid repository')
    sha = subprocess.check_output(['git', 'rev-parse', 'HEAD'], text=True).strip()
    answer = subprocess.run(['gitany', '--ci', '--json', '-R', f'github.com/{args.repository}', 'run', 'list',
                             '--workflow', 'ci.yml', '--sha', sha, '--event', 'push', '--branch', 'main', '-L', '100'],
                            text=True, capture_output=True, timeout=300)
    doc = json.loads(answer.stdout or '{}')
    if answer.returncode != 0:
        error = doc.get('error') or {}
        raise SystemExit(f"run list failed: kind={error.get('kind')} exit={answer.returncode} http={error.get('http')}")
    if not any(verified(run, args.repository, sha) for run in doc.get('data') or []):
        raise SystemExit(f'No successful main CI push run for exact publication source {sha}')
    print('Verified publication source:', sha)
