"""Only verified bot PR heads may request explicit CI dispatch; retries are idempotent."""
import importlib.util
import json
import re
from pathlib import Path

import pytest

pytestmark = pytest.mark.static
PATH = Path(__file__).resolve().parents[1] / '.github/scripts/autoupdate-dispatch.py'
spec = importlib.util.spec_from_file_location('autoupdate_dispatch', PATH)
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)
g = mod.g


@pytest.fixture
def context(tmp_path, monkeypatch):
    monkeypatch.chdir(tmp_path)
    monkeypatch.setenv('GITHUB_REPOSITORY', 'acme/index')
    Path('proposals.json').write_text(json.dumps({'packages': [
        {'id': 'xim:foo', 'status': 'created', 'url': 'https://github.com/acme/index/pull/12'}]}))
    monkeypatch.setattr('sys.argv', ['dispatch', '--proposals', 'proposals.json', '--base', 'validation'])
    pr = {'user': {'login': 'github-actions[bot]'}, 'base': {'ref': 'validation', 'sha': 'b' * 40},
          'head': {'ref': 'auto/bump-xim-foo-1.2.3', 'sha': 'a' * 40,
                   'repo': {'full_name': 'acme/index'}}}
    posts = []
    platform(monkeypatch, pr, [], posts)
    return pr, posts


def platform(monkeypatch, pr, runs, posts, *, cancelled=None, pulls=None, run_get=None):
    """GitHub as gitany answers it: the pull request as the platform states it (`api`),
    runs with gitany's phases (queued, running, done), destructive verbs recorded."""
    def api(host, repo, path):
        assert (host, repo) == (g.GITHUB, 'acme/index')
        assert re.fullmatch(r'repos/\{owner\}/\{repo\}/pulls/\d+', path)
        return json.loads(json.dumps(pulls(path) if pulls else pr))

    def run_list(host, repo, *, workflow='', branch='', sha='', event='', limit=100):
        # PR-triggered CI counts for idempotency too: no event filter
        assert (workflow, branch, event, limit) == ('ci.yml', pr['head']['ref'], '', 100)
        return json.loads(json.dumps(runs))

    def run_cancel(host, repo, run_id):
        if cancelled is None:
            raise AssertionError('no run is cancelled here')
        cancelled.append(run_id)

    def workflow_start(host, repo, workflow, ref, inputs):
        posts.append({'workflow': workflow, 'ref': ref, 'inputs': inputs})

    monkeypatch.setattr(g, 'api', api)
    monkeypatch.setattr(g, 'run_list', run_list)
    monkeypatch.setattr(g, 'run_cancel', run_cancel)
    monkeypatch.setattr(g, 'run_get', run_get or (lambda host, repo, run_id: {'id': run_id, 'status': 'done'}))
    monkeypatch.setattr(g, 'workflow_start', workflow_start)


def test_dispatches_only_the_verified_branch_and_candidate_base(context):
    _, posts = context
    mod.main()
    assert len(posts) == 1
    assert all(p['ref'] == 'auto/bump-xim-foo-1.2.3' for p in posts)
    assert posts[-1]['inputs'] == {'base_sha': 'b' * 40, 'head_sha': 'a' * 40}


def test_rejects_cross_repository_or_wrong_base(context):
    pr, posts = context
    pr['head']['repo']['full_name'] = 'other/index'
    with pytest.raises(ValueError, match='repository/base'):
        mod.main()
    assert posts == []


def test_never_dispatches_a_manual_package_pr(context):
    pr, posts = context
    pr['user']['login'] = 'maintainer'
    mod.main()
    assert posts == []
    assert json.loads(Path('dispatches.json').read_text())['dispatches'][0]['status'] == 'manual-pr-pending'


def test_resumes_only_missing_dispatches(context, monkeypatch):
    pr, posts = context
    platform(monkeypatch, pr, [{'id': '5', 'sha': 'a' * 40, 'status': 'done', 'conclusion': 'success'}], posts)
    mod.main()
    assert posts == []
    assert all(r['status'] == 'already-dispatched' for r in json.loads(Path('dispatches.json').read_text())['dispatches'])


@pytest.mark.parametrize('status,conclusion,expected', [
    ('done', 'failure', 1), ('done', 'timed_out', 1), ('done', 'startup_failure', 1),
    ('done', 'success', 0), ('running', 'none', 0), ('queued', 'none', 0),
])
def test_explicit_retry_keeps_successful_and_active_heads(context, monkeypatch, status, conclusion, expected):
    pr, posts = context
    monkeypatch.setattr('sys.argv', ['dispatch', '--proposals', 'proposals.json', '--base', 'validation', '--retry-failed'])
    platform(monkeypatch, pr, [{'id': '10', 'sha': pr['head']['sha'], 'status': status, 'conclusion': conclusion}], posts)
    mod.main()
    assert len(posts) == expected


def test_dispatch_budget_is_shared_by_all_proposals(context):
    pr, posts = context
    Path('proposals.json').write_text(json.dumps({'packages': [
        {'id': 'xim:foo', 'status': 'pending', 'url': f'https://github.com/acme/index/pull/{n}'}
        for n in range(12, 37)]}))
    mod.main()
    assert len(posts) == 20
    records = json.loads(Path('dispatches.json').read_text())['dispatches']
    assert sum(r['status'] == 'dispatch-deferred' for r in records) == 5


def test_retry_does_not_duplicate_an_existing_success_or_active_run(context, monkeypatch):
    pr, posts = context
    monkeypatch.setattr('sys.argv', ['dispatch', '--proposals', 'proposals.json', '--base', 'validation', '--retry-failed'])
    # the newest by id is the failure: an older success still protects the head
    platform(monkeypatch, pr, [
        {'id': '11', 'sha': pr['head']['sha'], 'status': 'done', 'conclusion': 'failure'},
        {'id': '9', 'sha': pr['head']['sha'], 'status': 'done', 'conclusion': 'success'}], posts)
    mod.main()
    assert posts == []


@pytest.mark.parametrize('status', ['created', 'updated', 'pending'])
def test_fixed_package_branch_dispatches_its_current_head(context, status):
    pr, posts = context
    pr['head']['ref'] = 'auto/bump-xim-foo'
    Path('proposals.json').write_text(json.dumps({'packages': [
        {'id': 'xim:foo', 'status': status, 'url': 'https://github.com/acme/index/pull/12'}]}))
    mod.main()
    assert len(posts) == 1
    assert posts[0]['ref'] == 'auto/bump-xim-foo'
    assert posts[0]['inputs']['head_sha'] == pr['head']['sha']


def test_refresh_cancels_obsolete_ci_and_dispatches_only_the_new_head(context, monkeypatch):
    pr, posts = context
    pr['head']['ref'] = 'auto/bump-xim-foo'
    cancelled = []
    platform(monkeypatch, pr, [
        {'id': '99', 'sha': 'old', 'status': 'running', 'event': 'workflow_dispatch'},
        {'id': '98', 'sha': 'old', 'status': 'queued', 'event': 'pull_request'},
        {'id': '97', 'sha': 'old', 'status': 'running', 'event': 'push'},
        {'id': '96', 'sha': 'old', 'status': 'done', 'event': 'workflow_dispatch'}], posts, cancelled=cancelled)
    mod.main()
    assert cancelled == ['99', '98']
    assert len(posts) == 1 and posts[0]['inputs']['head_sha'] == 'a' * 40


@pytest.mark.parametrize('finished,dispatched', [(True, 1), (False, 0)])
def test_a_refused_cancel_is_an_error_only_while_the_run_still_runs(context, monkeypatch, finished, dispatched):
    pr, posts = context
    pr['head']['ref'] = 'auto/bump-xim-foo'
    cancelled = []
    platform(monkeypatch, pr, [{'id': '99', 'sha': 'old', 'status': 'running', 'event': 'pull_request'}], posts,
             cancelled=cancelled, run_get=lambda host, repo, run_id: {'id': run_id, 'status': 'done' if finished else 'running'})

    def refused(host, repo, run_id):
        raise g.GitanyError('cannot cancel', returncode=8, kind='conflict', http=409)
    monkeypatch.setattr(g, 'run_cancel', refused)
    if finished:
        mod.main()
    else:
        with pytest.raises(g.GitanyError):
            mod.main()
    assert len(posts) == dispatched


def test_head_race_never_cancels_newer_ci_or_dispatches_a_stale_head(context, monkeypatch):
    pr, posts = context
    pr['head']['ref'] = 'auto/bump-xim-foo'
    reads = []

    def pulls(path):
        reads.append(path)
        value = json.loads(json.dumps(pr))
        if len(reads) > 1:
            value['head']['sha'] = 'newer'
        return value
    platform(monkeypatch, pr, [{'id': '99', 'sha': 'old', 'status': 'running', 'event': 'pull_request'}], posts,
             pulls=pulls)
    mod.main()
    assert posts == []
    assert json.loads(Path('dispatches.json').read_text())['dispatches'][0]['status'] == 'head-moved'


@pytest.mark.parametrize('retry', [False, True])
def test_a_run_held_for_approval_does_not_count_as_ci(context, monkeypatch, retry):
    """GitHub holds the PR-triggered run of a bot's pull request (action_required): it never ran."""
    pr, posts = context
    if retry:
        monkeypatch.setattr('sys.argv', ['dispatch', '--proposals', 'proposals.json', '--base', 'validation', '--retry-failed'])
    platform(monkeypatch, pr, [{'id': '7', 'sha': pr['head']['sha'], 'status': 'done',
                                'conclusion': 'action_required', 'event': 'pull_request'}], posts)
    mod.main()
    assert len(posts) == 1 and posts[0]['inputs']['head_sha'] == pr['head']['sha']
    assert json.loads(Path('dispatches.json').read_text())['dispatches'][0]['status'] == 'dispatched'
