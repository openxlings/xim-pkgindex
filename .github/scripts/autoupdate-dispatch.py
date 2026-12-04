#!/usr/bin/env python3
"""Dispatch read-only CI for verified bot PR heads when using GITHUB_TOKEN.

Through gitany (tools/gitany_client.py; GITANY_TOKEN_GITHUB in the step's
environment): the pull request is read as GitHub states it (`api`; gitany's
`pr get` states neither the base commit nor the head's repository, and both are
checked here), the runs of a workflow on the PR's branch by `run list`, an
obsolete run is stopped by `run cancel`, and CI starts by `workflow start` with
the base and head commits as its inputs.
"""
import argparse
import json
import os
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'tools'))

import gitany_client as g  # noqa: E402

ACTIVE = ('queued', 'running')  # gitany's phases of a run that has not finished
RETRIED = ('failure', 'cancelled', 'timed_out', 'startup_failure')
# A run GitHub holds for approval never ran: it covers no head and is not retried.
HELD = 'action_required'


def pull(repo, number):
    return g.api(g.GITHUB, repo, f'repos/{{owner}}/{{repo}}/pulls/{number}')


def main():
    parser = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    parser.add_argument('--proposals', required=True)
    parser.add_argument('--base', required=True)
    parser.add_argument('--output', default='dispatches.json')
    parser.add_argument('--max-dispatches', type=int, choices=range(1, 21), default=20, metavar='1..20')
    parser.add_argument('--retry-failed', action='store_true',
                        help='explicitly retry completed unsuccessful runs for an unchanged PR head')
    args = parser.parse_args()
    repo = os.environ['GITHUB_REPOSITORY']
    outcomes = []
    dispatched = 0
    for record in json.loads(Path(args.proposals).read_text())['packages']:
        if record['status'] not in ('created', 'updated', 'pending') or not record.get('url'):
            continue
        number = record['url'].rstrip('/').rsplit('/', 1)[-1]
        if not number.isdigit():
            raise ValueError('unexpected PR URL')
        pr = pull(repo, number)
        expected = 'auto/bump-' + re.sub(r'[^a-zA-Z0-9._-]', '-', record['id'])
        if pr['user']['login'] != 'github-actions[bot]' or not (pr['head']['ref'] == expected or pr['head']['ref'].startswith(expected + '-')):
            outcomes.append({'id': record['id'], 'status': 'manual-pr-pending'})
            continue
        if pr['base']['ref'] != args.base or pr['head']['repo']['full_name'] != repo:
            raise ValueError('bot PR repository/base mismatch')
        branch, sha = pr['head']['ref'], pr['head']['sha']
        workflows = ['ci.yml']
        for workflow in workflows:
            runs = [run for run in g.run_list(g.GITHUB, repo, workflow=workflow, branch=branch, limit=100)
                    if run.get('conclusion') != HELD]
            matching = [run for run in runs if run.get('sha') == sha]
            latest = max(matching, key=lambda run: int(run.get('id') or 0), default=None)
            protected = any(run.get('status') != 'done' or run.get('conclusion') == 'success'
                            for run in matching)
            retry = (args.retry_failed and not protected and latest and latest.get('status') == 'done'
                     and latest.get('conclusion') in RETRIED)
            if latest and not retry:
                outcomes.append({'id': record['id'], 'workflow': workflow, 'sha': sha, 'status': 'already-dispatched'})
                continue
            if dispatched >= args.max_dispatches:
                outcomes.append({'id': record['id'], 'workflow': workflow, 'sha': sha,
                                 'status': 'dispatch-deferred', 'reason': 'per-run CI dispatch limit reached'})
                continue
            fresh = pull(repo, number)
            if fresh['head']['sha'] != sha:
                outcomes.append({'id': record['id'], 'workflow': workflow, 'sha': sha, 'status': 'head-moved'})
                continue
            for previous in runs:
                if (previous.get('sha') != sha and previous.get('event') in ('pull_request', 'workflow_dispatch')
                        and previous.get('status') in ACTIVE):
                    try:
                        g.run_cancel(g.GITHUB, repo, previous['id'])
                    except g.GitanyError:
                        # The run may have completed between listing and cancellation.
                        if g.run_get(g.GITHUB, repo, previous['id']).get('status') != 'done':
                            raise
            # The inputs travel as key=value arguments: commit ids, no credential.
            g.workflow_start(g.GITHUB, repo, workflow, branch, {'base_sha': pr['base']['sha'], 'head_sha': sha})
            dispatched += 1
            outcomes.append({'id': record['id'], 'workflow': workflow, 'sha': sha, 'status': 'dispatched'})
    Path(args.output).write_text(json.dumps({'dispatches': outcomes}, indent=2) + '\n')


if __name__ == '__main__':
    main()
