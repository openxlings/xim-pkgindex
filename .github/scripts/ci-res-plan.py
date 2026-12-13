#!/usr/bin/env python3
"""Filter native resource builds before GitHub expands their runner matrix."""
import argparse
import json
from pathlib import Path


def select(entries, only):
    # `what`, or `what@version`: one version of a resource, so a new one is
    # built without rebuilding the ones already published. A comma-separated
    # list is a batch, built in one dispatch.
    if not only:
        return {'include': entries}
    selected, seen = [], set()
    for item in only.split(','):
        item = item.strip()
        what, _, version = item.partition('@')
        found = [e for e in entries
                 if e['what'] == what and (not version or e['version'] == version)]
        if not found:
            raise ValueError('Unknown resource: ' + item)
        for e in found:
            key = (e['what'], e['version'], e['arch'])
            if key not in seen:
                seen.add(key)
                selected.append(e)
    if not selected:
        raise ValueError('No resource named: ' + only)
    return {'include': selected}


if __name__ == '__main__':
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--only', default='')
    ap.add_argument('--github-output', type=Path, required=True)
    args = ap.parse_args()
    result = select(json.loads(Path('.github/res-build-matrix.json').read_text()), args.only)
    print(json.dumps(result, indent=2))
    with args.github_output.open('a') as f:
        f.write('matrix=' + json.dumps(result, separators=(',', ':')) + '\n')
