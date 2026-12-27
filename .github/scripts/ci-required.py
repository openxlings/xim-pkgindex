#!/usr/bin/env python3
"""Reject failed planning and any planned validation that did not succeed."""
import argparse
import json
import sys


def _cancelled_without_steps(name, jobs):
    """A dependency job cancelled before any step is infrastructure, not code.

    A reusable workflow answers once for all its jobs, so a runner that was never
    acquired for one leg must not excuse another leg that ran and failed.
    """
    related = [job for job in jobs
               if job.get('name') == name or str(job.get('name', '')).startswith(name + ' / ')]
    if any(job.get('conclusion') not in ('success', 'skipped', 'cancelled', 'abandoned') for job in related):
        return False
    cancelled = [job for job in related if job.get('conclusion') in ('cancelled', 'abandoned')]
    return bool(cancelled) and all(not job.get('steps') for job in cancelled)


def load_jobs(path):
    """Load the jobs API response, or degrade to None when it is unavailable.

    The needs payload already carries every planned validation result; job
    details only exempt a job cancelled before its first step. A transient
    API 502 must therefore not fail the gate, while a genuinely cancelled
    job still fails because needs-only classification is conservative.
    """
    if not path:
        return None
    try:
        with open(path, encoding='utf-8') as stream:
            raw = json.load(stream)
    except (OSError, ValueError) as error:
        print(f'warning: job data unavailable ({error}); classifying from needs only',
              file=sys.stderr)
        return None
    if isinstance(raw, list) and raw and isinstance(raw[0], dict) and 'jobs' in raw[0]:
        return [job for page in raw for job in page.get('jobs', [])]
    if isinstance(raw, dict):
        return raw.get('jobs', [])
    return raw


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
    parser.add_argument('--jobs', help="the jobs API's answer (one page of 100, through gitany api)")
    args = parser.parse_args()
    jobs = load_jobs(args.jobs)
    errors = failures(json.load(sys.stdin), jobs)
    if errors:
        sys.exit('\n'.join(errors))
    print('Every planned validation succeeded; other jobs were intentionally not selected.')
