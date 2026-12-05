#!/usr/bin/env python3
"""Publish only content relevant to this destination, from the verified SHA."""
import argparse
import fnmatch
import json
import subprocess
import urllib.request
from pathlib import Path

INDEX = ['pkgs/**', 'libs/**', 'xim-indexrepos.lua', 'index-compat.json', '.xpkgindex.json',
         'tools/build_xim_index_artifact.sh', 'tools/publish_index.py', 'tools/merge_index_pointer.py',
         'tools/xim_index_rolling.py', 'tools/gitany_client.py', 'tools/mirror_orgs.py',
         '.github/workflows/release-train.yml', '.github/actions/setup-gitany/**',
         '.github/scripts/ci-publication-scope.py', '.github/scripts/ci-verified-source.py']
SITE = ['pkgs/**', 'docs/**', 'README.md', 'README.zh.md', '.xpkgindex/**', '.xpkgindex.json', '.github/workflows/release-train.yml',
        '.github/scripts/ci-publication-scope.py', '.github/scripts/ci-verified-source.py']


POINTER = 'https://raw.githubusercontent.com/xlings-res/xim-index/main/xim-index-pointers.json'


def published_commit():
    """The commit the published index was built from, or None when it cannot be read."""
    try:
        request = urllib.request.Request(POINTER, headers={'User-Agent': 'xim-pkgindex-release-train'})
        with urllib.request.urlopen(request, timeout=30) as response:
            return json.loads(response.read())['indexes']['xim'].get('source_commit') or None
    except Exception as exc:  # the scope then falls back to the commit's own diff
        print(f'index: published commit unreadable ({exc.__class__.__name__}); diffing HEAD^')
        return None


def git(*args):
    return subprocess.run(['git', *args], text=True, capture_output=True)


def changed_paths(event, target, published=published_commit):
    """The paths a publication covers.

    A scheduled or manual run keeps its explicit catch-up meaning. A main-CI run covers its own
    commit; for the index it covers everything since the commit the published index was built
    from, because a commit whose main CI failed publishes nothing and the next green commit may
    touch no index path (a test file) and would otherwise leave the earlier ones unpublished.
    """
    if event == 'workflow_run' and target == 'index':
        base = published()
        if base and git('merge-base', '--is-ancestor', base, 'HEAD').returncode == 0:
            return git('diff', '--name-only', base, 'HEAD').stdout.splitlines()
    return git('diff', '--name-only', 'HEAD^', 'HEAD').stdout.splitlines()


def selected(paths, target):
    return any(fnmatch.fnmatchcase(p, pattern) for p in paths for pattern in (INDEX if target == 'index' else SITE))


if __name__ == '__main__':
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--target', choices=['index','site'], required=True)
    ap.add_argument('--event', required=True)
    ap.add_argument('--github-output', type=Path, required=True)
    args = ap.parse_args()
    # Scheduled/manual runs retain their explicit catch-up / repair semantics.
    paths = changed_paths(args.event, args.target)
    changed = args.event != 'workflow_run' or selected(paths, args.target)
    print(f'{args.target}: changed={changed}; {paths}')
    with args.github_output.open('a') as f:
        f.write('changed=' + str(changed).lower() + '\n')
