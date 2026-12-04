"""Durable state survives runners and rejects stale writers instead of losing queued work."""
import importlib.util
import json
from pathlib import Path

import pytest

pytestmark = pytest.mark.static
ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('autoupdate_state', ROOT / '.github/scripts/autoupdate-state.py')
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)
g = mod.g
BRANCH = 'auto/update-state'


@pytest.fixture
def store(tmp_path, monkeypatch):
    """GitHub as gitany answers it: `file put` only creates without an expected sha,
    and replaces only while the file is at the sha it names (a conflict otherwise)."""
    remote = {'branch': False, 'file': None, 'writes': 0, 'branches': 0}
    monkeypatch.setenv('GITHUB_SHA', 'a' * 40)

    def file_get(host, repo, path, *, ref=''):
        assert (host, path, ref) == (g.GITHUB, 'state.json', BRANCH)
        return dict(remote['file']) if remote['file'] else None

    def api(host, repo, path):
        assert path == 'repos/{owner}/{repo}/git/ref/heads/' + BRANCH
        if not remote['branch']:
            raise g.GitanyError('no such ref', returncode=7, kind='not_found', http=404)
        return {'ref': 'refs/heads/' + BRANCH}

    def branch_create(host, repo, name, ref):
        assert (name, ref) == (BRANCH, 'a' * 40)
        remote['branch'] = True
        remote['branches'] += 1
        return {'action': 'created'}

    def file_put(host, repo, path, source, message, *, expect_sha='', branch=''):
        assert branch == BRANCH and remote['branch'], 'a put goes to an existing branch'
        current = remote['file']
        if (current['sha'] if current else '') != expect_sha:
            raise g.GitanyError('the file moved', returncode=8, kind='conflict', http=409)
        text = source.read_bytes().decode('utf-8')
        remote['writes'] += 1
        remote['file'] = {'sha': g.git_blob_id(text.encode('utf-8')), 'text': text}
        return {'action': 'updated' if current else 'created', 'sha': remote['file']['sha']}

    for name, fn in [('file_get', file_get), ('api', api), ('branch_create', branch_create), ('file_put', file_put)]:
        monkeypatch.setattr(g, name, fn)
    return remote, tmp_path / 'state.json', tmp_path / 'metadata.json'


def test_cursor_and_queue_survive_a_fresh_runner(store, tmp_path):
    remote, path, metadata = store
    mod.load('acme/index', path, metadata)
    progress = {'cursor': 'xim:pnpm', 'queue': [{'record': {'id': 'xim:foo', 'candidate': '2.0'}}]}
    path.write_text(json.dumps(progress))
    assert mod.save('acme/index', path, metadata)['status'] == 'saved'
    next_path, next_meta = tmp_path / 'next.json', tmp_path / 'next-meta.json'
    mod.load('acme/index', next_path, next_meta)
    assert json.loads(next_path.read_text()) == progress
    assert remote['writes'] == 1 and remote['branches'] == 1
    assert mod.save('acme/index', next_path, next_meta)['status'] == 'unchanged'
    assert remote['writes'] == 1


def test_a_second_save_of_one_run_replaces_its_own_write(store):
    remote, path, metadata = store
    mod.load('acme/index', path, metadata)
    for cursor in ('xim:a', 'xim:b'):
        path.write_text(json.dumps({'cursor': cursor, 'queue': []}))
        assert mod.save('acme/index', path, metadata)['status'] == 'saved'
    assert remote['writes'] == 2 and remote['branches'] == 1
    assert json.loads(remote['file']['text'])['cursor'] == 'xim:b'


def test_stale_writer_cannot_replace_a_newer_queue(store, tmp_path):
    remote, path, metadata = store
    mod.load('acme/index', path, metadata)
    stale_path, stale_meta = tmp_path / 'stale.json', tmp_path / 'stale-meta.json'
    mod.load('acme/index', stale_path, stale_meta)
    path.write_text(json.dumps({'cursor': 'xim:z', 'queue': []}))
    mod.save('acme/index', path, metadata)
    with pytest.raises(ValueError, match='changed during this run'):
        mod.save('acme/index', stale_path, stale_meta)
    assert remote['writes'] == 1
    assert json.loads(remote['file']['text'])['cursor'] == 'xim:z'


def test_a_writer_that_wins_the_race_after_the_check_is_a_stale_write(store, monkeypatch):
    remote, path, metadata = store
    mod.load('acme/index', path, metadata)
    path.write_text(json.dumps({'cursor': 'xim:a', 'queue': []}))
    put = g.file_put

    def racing(*args, **kwargs):
        remote['file'] = {'sha': 'f' * 40, 'text': '{}'}  # another run wrote between the read and the put
        return put(*args, **kwargs)
    monkeypatch.setattr(g, 'file_put', racing)
    with pytest.raises(ValueError, match='changed during this run'):
        mod.save('acme/index', path, metadata)
    assert remote['writes'] == 0


def test_a_partial_read_is_never_taken_for_the_state(store, tmp_path):
    remote, path, metadata = store
    # GitHub's contents API states a file over 1 MB with its sha and without its bytes
    remote['branch'] = True
    remote['file'] = {'sha': g.git_blob_id(b'{"cursor": "xim:big"}\n'), 'text': ''}
    with pytest.raises(ValueError, match='not read whole'):
        mod.load('acme/index', path, metadata)
    metadata.write_text(json.dumps({'branch': BRANCH, 'sha': remote['file']['sha']}))
    path.write_text('{}')
    with pytest.raises(ValueError, match='not read whole'):
        mod.save('acme/index', path, metadata)
    assert remote['writes'] == 0


def test_legacy_cache_is_migrated_only_when_durable_state_is_absent(store):
    remote, path, metadata = store
    path.write_text(json.dumps({'cursor': 'xim:libxcb', 'waiting': {}}))
    mod.load('acme/index', path, metadata)
    assert json.loads(path.read_text())['cursor'] == 'xim:libxcb'
    mod.save('acme/index', path, metadata)
    path.write_text(json.dumps({'cursor': 'old-cache'}))
    mod.load('acme/index', path, metadata)
    assert json.loads(path.read_text())['cursor'] == 'xim:libxcb'
    assert remote['writes'] == 1


def test_malformed_or_wrong_branch_state_never_writes(store):
    remote, path, metadata = store
    mod.load('acme/index', path, metadata)
    path.write_text('[]')
    with pytest.raises(ValueError, match='invalid updater'):
        mod.save('acme/index', path, metadata)
    path.write_text('{}')
    metadata.write_text(json.dumps({'branch': 'main', 'sha': None}))
    with pytest.raises(ValueError, match='branch mismatch'):
        mod.save('acme/index', path, metadata)
    assert remote['writes'] == 0


def test_a_platform_failure_exits_with_gitany_s_code_and_its_record(store, tmp_path, monkeypatch, capsys):
    def refused(*args, **kwargs):
        raise g.GitanyError('token lacks contents: read', returncode=4, kind='auth', http=403)
    monkeypatch.setattr(g, 'file_get', refused)
    monkeypatch.setenv('GITHUB_REPOSITORY', 'acme/index')
    monkeypatch.setattr('sys.argv', ['state', 'load', '--state', str(tmp_path / 's.json'),
                                     '--metadata', str(tmp_path / 'm.json')])
    assert mod.main() == 4
    assert '"kind": "auth"' in capsys.readouterr().err
