#!/usr/bin/env python3
"""Persist the updater cursor/queue on a dedicated branch with compare-and-swap.

The state is `state.json` on the branch `auto/update-state`, read and written
through gitany (tools/gitany_client.py; GITANY_TOKEN_GITHUB in the step's
environment). `load` reads it with its blob sha; `save` writes it only while the
file is still at that sha (`file put --expect-sha`), so a stale writer fails
instead of replacing a newer queue.
"""
import argparse
import json
import os
import re
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'tools'))

import gitany_client as g  # noqa: E402

BRANCH = 'auto/update-state'
FILE = 'state.json'
STALE = 'durable state changed during this run; refusing to overwrite'


def validate(state):
    if (not isinstance(state, dict) or not isinstance(state.get('cursor', ''), str)
            or not isinstance(state.get('waiting', {}), dict)
            or not isinstance(state.get('queue', []), list)):
        raise ValueError('invalid updater progress/queue; refusing to replace durable state')
    return state


def stored_file(repo, branch):
    """`{sha, text}` of the state on `branch`; None while the branch or the file is absent.
    The text must hash to the blob sha GitHub states: its contents API serves a file
    over 1 MB without its bytes, and a partial read is never taken for the state."""
    stored = g.file_get(g.GITHUB, repo, FILE, ref=branch)
    if stored is None:
        return None
    text = stored.get('text')
    if text is None or g.git_blob_id(text.encode('utf-8')) != stored.get('sha'):
        raise ValueError('durable state was not read whole; refusing to use or replace it')
    return stored


def branch_exists(repo, branch):
    try:
        g.api(g.GITHUB, repo, f'repos/{{owner}}/{{repo}}/git/ref/heads/{branch}')
    except g.GitanyError as exc:
        if exc.kind == 'not_found' or exc.http == 404:
            return False
        raise
    return True


def load(repo, path, metadata, branch=BRANCH):
    stored = stored_file(repo, branch)
    if stored:
        state = validate(json.loads(stored['text']))
        path.write_text(json.dumps(state), encoding='utf-8')
    elif path.exists():
        validate(json.loads(path.read_text(encoding='utf-8')))  # One-time legacy cache migration.
    else:
        path.write_text(json.dumps({'version': 1, 'queue': []}), encoding='utf-8')
    metadata.write_text(json.dumps({'branch': branch, 'sha': stored['sha'] if stored else None}), encoding='utf-8')
    return {'status': 'loaded' if stored else 'initialized', 'branch': branch}


def save(repo, path, metadata, branch=BRANCH):
    state = validate(json.loads(path.read_text(encoding='utf-8')))
    expected = json.loads(metadata.read_text(encoding='utf-8'))
    if expected.get('branch') != branch:
        raise ValueError('durable state branch mismatch')
    current = stored_file(repo, branch)
    if (current['sha'] if current else None) != expected.get('sha'):
        raise ValueError(STALE)
    data = (json.dumps(state, ensure_ascii=False, sort_keys=True) + '\n').encode('utf-8')
    if current and current['text'].encode('utf-8') == data:
        return {'status': 'unchanged', 'branch': branch}
    if not current and not branch_exists(repo, branch):
        sha = os.environ['GITHUB_SHA']
        if not re.fullmatch(r'[0-9a-f]{40}', sha):
            raise ValueError('expected a full source commit for the state branch')
        g.branch_create(g.GITHUB, repo, branch, sha)
    with tempfile.TemporaryDirectory() as tmp:
        source = Path(tmp) / FILE
        source.write_bytes(data)
        try:
            # without an expected sha a put only creates: a writer that created it first is a conflict
            done = g.file_put(g.GITHUB, repo, FILE, source, 'chore: persist updater queue and cursor',
                              expect_sha=expected.get('sha') or '', branch=branch)
        except g.GitanyError as exc:
            if exc.kind == 'conflict':
                raise ValueError(STALE) from exc
            raise
    metadata.write_text(json.dumps({'branch': branch, 'sha': done['sha']}), encoding='utf-8')
    return {'status': 'saved', 'branch': branch}


def main():
    parser = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    parser.add_argument('command', choices=['load', 'save'])
    parser.add_argument('--state', type=Path, default=Path('.update-state.json'))
    parser.add_argument('--metadata', type=Path, default=Path('.update-state-store.json'))
    args = parser.parse_args()
    command = load if args.command == 'load' else save
    try:
        print(json.dumps(command(os.environ['GITHUB_REPOSITORY'], args.state, args.metadata)))
    except g.GitanyError as exc:
        print(f'gitany: {exc} {json.dumps(exc.record())}', file=sys.stderr)
        return exc.returncode or 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
