#!/usr/bin/env python3
"""Reject failed planning and any planned validation that did not succeed."""
import argparse
import json
import sys


def _cancelled_without_steps(name, jobs):
    """A dependency job cancelled before any step is infrastructure, not code."""
    related = [job for job in jobs
               if job.get('name') == name or str(job.get('name', '')).startswith(name + ' / ')]
    cancelled = [job for job in related if job.get('conclusion') in ('cancelled', 'abandoned')]
    return bool(cancelled) and all(not job.get('steps') for job in cancelled)


def failures(needs, jobs=None):
    if needs.get('plan', {}).get('result') != 'success':
        return ['plan did not succeed']
    flags = needs['plan']['outputs']
    expected = {name for name, value in flags.items()
                if value == 'true' and name not in ('closure', 'mirror_precheck', 'index_full')}
    # install is a reusable workflow too; every caller job must be accounted for.
    errors = []
    for name, job in needs.items():
        if name == 'plan':
            continue
        status = job['result']
        if status in ('cancelled', 'abandoned') and jobs and _cancelled_without_steps(name, jobs):
            continue
        if status in ('failure', 'cancelled', 'abandoned') or (name in expected and status != 'success'):
            errors.append(f'{name}: {status}')
    errors.extend(f'{name}: missing result' for name in expected if name not in needs)
    return errors


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--jobs', help='gh api .../jobs --paginate output')
    args = parser.parse_args()
    jobs = None
    if args.jobs:
        raw = json.load(open(args.jobs, encoding='utf-8'))
        if isinstance(raw, list) and raw and isinstance(raw[0], dict) and 'jobs' in raw[0]:
            jobs = [job for page in raw for job in page.get('jobs', [])]
        elif isinstance(raw, dict):
            jobs = raw.get('jobs', [])
        else:
            jobs = raw
    errors = failures(json.load(sys.stdin), jobs)
    if errors:
        sys.exit('\n'.join(errors))
    print('Every planned validation succeeded; other jobs were intentionally not selected.')
