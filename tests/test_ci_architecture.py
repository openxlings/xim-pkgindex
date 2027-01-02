"""Scheduling is a safety boundary: prove coverage and reject false green gates."""
import importlib.util
import json
from pathlib import Path
import re
import subprocess

import pytest
import yaml

pytestmark = pytest.mark.static
ROOT = Path(__file__).resolve().parents[1]


def module(name):
    spec = importlib.util.spec_from_file_location(name.replace('-', '_'), ROOT / '.github/scripts' / (name + '.py'))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


planner = module('ci-plan')
gate = module('ci-required')
PROFILES = json.loads((ROOT / '.github/ci-profiles.json').read_text())


def pkg(deps='', imports=''):
    return 'package = {name="test", xpm = {linux = {["1"] = {}}}, deps = {' + deps + '}}\n' + imports


def test_docs_do_not_allocate_package_runners():
    p = planner.plan(['docs/guide.md'], {}, {}, PROFILES)
    assert p['install_matrix'] == {'include': []}
    assert p['flags']['site_check']
    assert not p['flags']['eden_smoke']


def test_shared_module_change_reaches_importers_and_consumers():
    files = {'libs/shell.lua': 'return {}',
             'libs/sysroot.lua': 'import("xim.pkgindex.shell")',
             'pkgs/a/a.lua': pkg(imports='import("xim.pkgindex.sysroot")'),
             'pkgs/b/b.lua': pkg('"xim:a@1"'),
             'pkgs/c/c.lua': pkg()}
    assert planner.affected(['libs/shell.lua'], files, files) == ['pkgs/a/a.lua', 'pkgs/b/b.lua']


def test_deleted_provider_keeps_its_consumers():
    before = {'pkgs/a/a.lua': pkg(), 'pkgs/b/b.lua': pkg('"xim:a"')}
    after = {'pkgs/b/b.lua': before['pkgs/b/b.lua']}
    assert planner.affected(['pkgs/a/a.lua'], before, after) == ['pkgs/b/b.lua']


def test_removed_import_does_not_hide_affected_package():
    before = {'libs/x.lua': '', 'pkgs/a/a.lua': pkg(imports='import("xim.pkgindex.x")')}
    after = {'pkgs/a/a.lua': pkg()}
    assert planner.affected(['libs/x.lua'], before, after) == ['pkgs/a/a.lua']


def test_metadata_only_still_checks_site_and_index(monkeypatch):
    monkeypatch.setattr(planner, 'runtime_changed', lambda before, after: False)
    p = planner.plan(['pkgs/a/a.lua'], {'pkgs/a/a.lua': 'before'}, {'pkgs/a/a.lua': 'after'}, PROFILES)
    assert p['packages'] == []
    assert p['flags']['site_check'] and p['flags']['ci_xpkg_test']


def test_only_supported_platform_allocated(monkeypatch):
    monkeypatch.setattr(planner, 'supported_platforms', lambda src: {'linux'})
    p = planner.plan(['pkgs/a/a.lua'], {}, {'pkgs/a/a.lua': pkg()}, PROFILES)
    assert [t['platform'] for t in p['install_matrix']['include']] == ['linux']



def test_htmlq_intel_macos_resource_does_not_allocate_an_arm_runner():
    pytest.importorskip('xpkgindex_update')
    path = 'pkgs/h/htmlq.lua'
    source = (ROOT / path).read_text()
    p = planner.plan([path], {}, {path: source}, PROFILES)
    assert {(job['platform'], job['os']) for job in p['install_matrix']['include']} == {
        ('linux', 'ubuntu-latest'), ('windows', 'windows-latest'),
    }
    assert p['packages'] == [path]
    assert p['flags']['ci_candidates'], 'resource validation must remain selected'


def test_latest_platform_resources_select_compatible_native_jobs():
    pytest.importorskip('xpkgindex_update')
    def recipe(arches, platform='macosx'):
        hashes = ', '.join(arch + ' = "hash"' for arch in arches)
        return ('package = {name="test", archs={"x86_64", "aarch64"}, xpm={' + platform + '={'
                '["latest"]={ref="2"}, ["1"]={sha256={x86_64="old"}},'
                '["2"]={sha256={' + hashes + '}}}}}')
    files = {
        'pkgs/i/intel.lua': recipe(['x86_64']),
        'pkgs/a/arm.lua': recipe(['aarch64']),
        'pkgs/m/mixed.lua': recipe(['x86_64', 'aarch64']),
        'pkgs/l/linux-arm.lua': recipe(['aarch64'], 'linux'),
    }
    p = planner.plan(list(files), {}, files, PROFILES)
    jobs = p['install_matrix']['include']
    mac = next(job for job in jobs if job['platform'] == 'macosx')
    assert mac['os'] == 'macos-latest'
    assert mac['files'].split() == ['pkgs/a/arm.lua', 'pkgs/m/mixed.lua']
    assert mac['edited'] == mac['files']
    assert mac['overlay'].split() == ['pkgs/a/arm.lua', 'pkgs/i/intel.lua', 'pkgs/m/mixed.lua']
    linux = next(job for job in jobs if job['platform'] == 'linux')
    assert linux['os'] == 'ubuntu-24.04-arm'
    assert linux['files'] == 'pkgs/l/linux-arm.lua'
    assert len(jobs) == 2
    assert p['flags']['ci_candidates']


def test_a_32_bit_x86_resource_is_verified_without_a_native_job():
    pytest.importorskip('xpkgindex_update')
    source = ('package = {name="test", archs={"x86_64", "aarch64", "x86"}, xpm={linux={'
              '["latest"]={ref="1"}, ["1"]={sha256={x86_64="x", aarch64="a", x86="i"}}}}}')
    assert planner.installation_runner(source, 'linux') == 'ubuntu-latest'


def test_opaque_target_metadata_stays_conservative():
    assert planner.installation_runner('package = make_recipe()', 'macosx') == 'macos-latest'


def test_declared_architecture_limit_intersects_the_latest_resources():
    pytest.importorskip('xpkgindex_update')
    source = ('package = {name="test", archs={"amd64"}, xpm={macosx={'
              '["latest"]={ref="1"}, ["1"]={sha256={x86_64="x", aarch64="a"}}}}}')
    assert planner.installation_runner(source, 'macosx') is None


def test_shared_native_policy_changes_validate_both_planners():
    p = planner.plan(['tools/ci_targets.py'], {}, {}, PROFILES)
    assert p['framework']
    assert p['flags']['ci_tools'] and p['flags']['ci_candidates']


def test_planner_regressions_use_the_same_pinned_parser_as_planning():
    jobs = yaml.safe_load((ROOT / '.github/workflows/ci-tools.yml').read_text())['jobs']
    steps = jobs['tools']['steps']
    parser = next(step for step in steps if step.get('with', {}).get('repository') == 'openxlings/xpkgindex-update')
    assert parser['with']['ref'] == '3a499d24a05a1946d86dee14146d74550c667eee'
    tests = next(step for step in steps if step.get('name') == 'CI architecture regression tests')
    assert tests['env']['PYTHONPATH'] == '.updater/src'


def test_framework_uses_real_cross_platform_canaries():
    files = {p: pkg() for p in planner.SAMPLES}
    p = planner.plan(['.github/scripts/ci-plan.py'], files, files, PROFILES)
    assert p['packages'] == sorted(files)
    assert p['closure']


def test_the_canaries_come_from_hosts_that_serve_githubs_machines():
    hosts = {url.split('/')[2] for p in planner.SAMPLES
             for url in re.findall(r'(?:url|GLOBAL) *= *"(https://[^"]+)"', (ROOT / p).read_text(encoding='utf-8'))}
    assert hosts == {'github.com'}


def test_dependency_cycles_terminate():
    files = {'pkgs/a/a.lua': pkg('"xim:b"'), 'pkgs/b/b.lua': pkg('"xim:a"')}
    assert planner.affected(['pkgs/a/a.lua'], files, files) == sorted(files)


@pytest.mark.parametrize('state', ['failure', 'cancelled', 'skipped'])
def test_planned_job_must_succeed(state):
    assert gate.failures({'plan': {'result': 'success', 'outputs': {'install': 'true'}},
                          'install': {'result': state}})


@pytest.mark.parametrize('result', ['cancelled', 'abandoned'])
def test_cancelled_with_zero_steps_is_infra_not_code(result):
    jobs = [{'name': 'install / install (macosx)', 'conclusion': 'cancelled', 'steps': []}]
    assert gate.failures({'plan': {'result': 'success', 'outputs': {'install': 'true'}},
                          'install': {'result': result}}, jobs) == []


@pytest.mark.parametrize('conclusion', ['failure', 'timed_out', None])
def test_an_unacquired_leg_does_not_excuse_a_failed_one(conclusion):
    jobs = [{'name': 'install / install (macosx)', 'conclusion': 'cancelled', 'steps': []},
            {'name': 'install / install (linux)', 'conclusion': conclusion, 'steps': [{'name': 'run'}]}]
    assert gate.failures({'plan': {'result': 'success', 'outputs': {'install': 'true'}},
                          'install': {'result': 'abandoned'}}, jobs) == ['install: abandoned']


def test_missing_job_data_falls_back_to_needs_only(tmp_path, capsys):
    assert gate.load_jobs(str(tmp_path / 'missing.json')) is None
    assert 'classifying from needs only' in capsys.readouterr().err


def test_truncated_job_data_falls_back_to_needs_only(tmp_path, capsys):
    path = tmp_path / 'truncated.json'
    path.write_text('{"jobs": [', encoding='utf-8')
    assert gate.load_jobs(str(path)) is None
    assert 'classifying from needs only' in capsys.readouterr().err


def test_needs_only_fallback_keeps_a_cancelled_job_red():
    assert gate.failures({'plan': {'result': 'success', 'outputs': {'install': 'true'}},
                          'install': {'result': 'cancelled'}}, None) == ['install: cancelled']


def test_index_full_is_a_plan_hint_not_a_job():
    assert gate.failures({'plan': {'result': 'success', 'outputs': {'index_full': 'true'}}}) == []


def test_missing_planned_job_is_not_green():
    assert gate.failures({'plan': {'result': 'success', 'outputs': {'install': 'true'}}})


def test_planning_failure_is_not_green():
    assert gate.failures({'plan': {'result': 'failure'}})


def test_intentionally_unneeded_job_can_skip():
    assert gate.failures({'plan': {'result': 'success', 'outputs': {'install': 'false'}},
                          'install': {'result': 'skipped'}}) == []


def workflow(name):
    d = yaml.safe_load((ROOT / '.github/workflows' / name).read_text())
    return d, d.get('on', d.get(True, {}))


def test_one_pr_entry_and_no_feature_push_duplication():
    for profile in PROFILES.values():
        d, on = workflow(profile['workflow'])
        assert 'workflow_call' in on
        assert 'pull_request' not in on and 'push' not in on
    d, on = workflow('ci.yml')
    assert 'pull_request' in on and on['pull_request'] is None
    assert on['push']['branches'] == ['main']
    assert d['jobs']['required']['if'] == 'always()'
    expected = set(PROFILES) | {'ci_candidates', 'install', 'plan'}
    assert set(d['jobs']['required']['needs']) == expected
    assert expected <= set(d['jobs'])


def test_workflow_only_change_does_not_schedule_package_acceptance():
    p = planner.plan(['.github/workflows/luban-agent-workspace.yml'], {}, {}, PROFILES)
    assert not p['flags']['luban_agent_workspace']
    assert p['flags']['ci_tools']


def test_profile_routes_watch_their_own_executors():
    for profile in PROFILES.values():
        assert '.github/workflows/' + profile['workflow'] in profile['paths']


def test_bot_dispatch_compares_complete_pr_not_last_commit():
    src = (ROOT / '.github/scripts/autoupdate-dispatch.py').read_text()
    assert "workflows = ['ci.yml']" in src
    assert "'base_sha': pr['base']['sha'], 'head_sha': sha" in src


def test_snapshot_detects_rename_as_delete_and_add(tmp_path):
    subprocess.run(['git', 'init', '-q', str(tmp_path)], check=True)
    def commit(message):
        subprocess.run(['git', '-C', str(tmp_path), 'add', '.'], check=True)
        subprocess.run(['git', '-C', str(tmp_path), '-c', 'user.name=CI', '-c', 'user.email=ci@example.invalid',
                        'commit', '-qm', message], check=True)
        return planner.git(tmp_path, 'rev-parse', 'HEAD')
    f = tmp_path / 'pkgs/a/a.lua'
    f.parent.mkdir(parents=True)
    f.write_text(pkg())
    base = commit('base')
    f.rename(f.with_name('renamed.lua'))
    head = commit('rename')
    changes = planner.git(tmp_path, 'diff', '--name-only', '--no-renames', base, head).splitlines()
    assert changes == ['pkgs/a/a.lua', 'pkgs/a/renamed.lua']


def test_resource_only_does_not_expand_unrelated_runners():
    res = module('ci-res-plan')
    entries = json.loads((ROOT / '.github/res-build-matrix.json').read_text())
    result = res.select(entries, 'sample-music')
    assert len(result['include']) == 1
    assert all(e['what'] == 'sample-music' for e in result['include'])
    with pytest.raises(ValueError, match='Unknown'):
        res.select(entries, 'typo')


def test_linux_toolchain_change_does_not_start_macos_baseline():
    mod = module('ci-toolchain-plan')
    rows = mod.select(['pkgs/g/gcc.lua', 'pkgs/m/musl-gcc.lua'])['include']
    assert {r['tool'] for r in rows} == {'gcc', 'musl-gcc'}
    assert {r['platform'] for r in rows} == {'linux'}
    assert len(mod.select([])['include']) == 2


def test_the_index_scope_reaches_back_to_the_published_commit(tmp_path, monkeypatch):
    """A red main CI publishes nothing; the next green commit may touch no index path."""
    mod = module('ci-publication-scope')
    repo = tmp_path / 'repo'
    repo.mkdir()

    def git(*args):
        return subprocess.run(['git', '-C', str(repo), '-c', 'user.name=t', '-c', 'user.email=t@example.invalid',
                               '-c', 'commit.gpgsign=false', *args], check=True, capture_output=True, text=True).stdout.strip()

    git('init', '-q')
    steps = [('docs.md', 'published'), ('pkgs/a/a.lua', 'a package, CI red'), ('tests/t.py', 'a test, CI green')]
    shas = []
    for name, message in steps:
        (repo / name).parent.mkdir(parents=True, exist_ok=True)
        (repo / name).write_text(message)
        git('add', '-A')
        git('commit', '-q', '-m', message)
        shas.append(git('rev-parse', 'HEAD'))
    monkeypatch.chdir(repo)
    # the commit's own diff names only the test: nothing would publish
    assert not mod.selected(mod.changed_paths('workflow_run', 'index', lambda: None), 'index')
    # since the published commit the package is in the diff
    assert 'pkgs/a/a.lua' in mod.changed_paths('workflow_run', 'index', lambda: shas[0])
    assert mod.selected(mod.changed_paths('workflow_run', 'index', lambda: shas[0]), 'index')
    # a published commit that is not an ancestor falls back to the commit's own diff
    assert mod.changed_paths('workflow_run', 'index', lambda: '0' * 40) == ['tests/t.py']
    # the site keeps the commit's own diff
    assert mod.changed_paths('workflow_run', 'site', lambda: shas[0]) == ['tests/t.py']


def test_publication_follows_build_inputs_too():
    mod = module('ci-publication-scope')
    assert mod.selected(['tools/build_xim_index_artifact.sh'], 'index')
    assert mod.selected(['libs/sysroot.lua'], 'index')
    assert not mod.selected(['docs/guide.md'], 'index')
    assert mod.selected(['docs/guide.md'], 'site')
    for filename in ['release-train.yml']:
        d, on = workflow(filename)
        assert on['workflow_run']['workflows'] == ['CI']
        assert on['workflow_run']['branches'] == ['main']
        assert 'pull_request' not in on
        # The workflow_run head_sha must stay in the checkout chain: a manual
        # dispatch may prepend its own ref, but the CI-verified fallback can
        # never be dropped.
        assert any('github.event.workflow_run.head_sha || github.sha' in (step.get('with', {}).get('ref') or '')
                   for job in d['jobs'].values() for step in job.get('steps', []))


def test_automatic_mirror_is_frozen_and_retry_requires_ci_mirror():
    """The auto mirror is gone during token rotation; the queue still refuses a non-mirror package."""
    import subprocess
    assert not (ROOT / '.github/workflows/xpkg-mirror.yml').exists()
    out = ROOT / '.pytest-mirror-plan.json'
    try:
        refused = subprocess.run(['python3', 'tools/xpkg_mirror_queue.py', '--workspace', '.', 'plan', '--head', 'HEAD',
                                  '--only', 'cmake', '--out', str(out)], cwd=ROOT, capture_output=True, text=True)
        assert refused.returncode != 0 and 'ci = { mirror = true }' in refused.stderr
    finally:
        out.unlink(missing_ok=True)


def test_multicommit_pr_keeps_earlier_package_change(tmp_path):
    import sys
    subprocess.run(['git', 'init', '-q', str(tmp_path)], check=True)
    (tmp_path / '.github').mkdir()
    (tmp_path / '.github/ci-profiles.json').write_text(json.dumps(PROFILES))
    def commit(message):
        subprocess.run(['git', '-C', str(tmp_path), 'add', '.'], check=True)
        subprocess.run(['git', '-C', str(tmp_path), '-c', 'user.name=CI', '-c', 'user.email=ci@example.invalid',
                        'commit', '-qm', message], check=True)
        return planner.git(tmp_path, 'rev-parse', 'HEAD')
    base = commit('base')
    f = tmp_path / 'pkgs/a/a.lua'
    f.parent.mkdir(parents=True)
    f.write_text(pkg())
    commit('package')
    (tmp_path / 'README.md').write_text('second commit changes documentation only')
    head = commit('docs')
    subprocess.run([sys.executable, str(ROOT / '.github/scripts/ci-plan.py'), '--base', base, '--head', head],
                   cwd=tmp_path, check=True, capture_output=True)
    result = json.loads((tmp_path / 'ci-plan.json').read_text())
    assert result['packages'] == ['pkgs/a/a.lua']
    assert result['base_sha'] == base and result['head_sha'] == head


def test_display_metadata_is_excluded_but_hooks_and_coordinates_stay():
    a = (('table', {'description': ('string', 'before'), 'name': ('string', 'tool'),
                    'xpm': ('table', {'resource': 'old'})}), 'prefix', 'install hook')
    b = (('table', {**a[0][1], 'description': ('string', 'after')}), a[1], a[2])
    assert planner.runtime_inputs(a) == planner.runtime_inputs(b)
    c = (('table', {**a[0][1], 'name': ('string', 'other')}), a[1], a[2])
    assert planner.runtime_inputs(a) != planner.runtime_inputs(c)
    assert planner.runtime_inputs(a) != planner.runtime_inputs((a[0], a[1], 'changed hook'))


@pytest.mark.parametrize('field,value', [('sha', 'other'), ('branch', 'feature'),
    ('event', 'pull_request'), ('status', 'running'), ('conclusion', 'failure'),
    ('head_repo', 'foreign/repo')])
def test_publication_cannot_bypass_source_gate(field, value):
    mod = module('ci-verified-source')
    # gitany's run shape (gitany.v1)
    run = dict(sha='a' * 40, branch='main', event='push', status='done',
               conclusion='success', head_repo='acme/index')
    assert mod.verified(run, 'acme/index', 'a' * 40)
    run[field] = value
    assert not mod.verified(run, 'acme/index', 'a' * 40)


def test_readme_translation_changes_receive_documentation_validation():
    p = planner.plan(['README.zh.md'], {}, {}, PROFILES)
    assert p['flags']['site_check']
    assert p['install_matrix']['include'] == []
    assert module('ci-publication-scope').selected(['README.zh.md'], 'site')


def test_a_large_install_plan_is_sharded(monkeypatch):
    monkeypatch.setattr(planner, 'supported_platforms', lambda src: {'linux'})
    files = {f'pkgs/p/p{i:03}.lua': pkg() for i in range(planner.INSTALL_SHARD_SIZE * 2 + 1)}
    p = planner.plan(sorted(files), {}, files, PROFILES)
    shards = p['install_matrix']['include']
    assert [s['shard'] for s in shards] == ['1/3', '2/3', '3/3']
    planned = [f for s in shards for f in s['files'].split()]
    assert sorted(planned) == sorted(files)
    assert max(len(s['files'].split()) for s in shards) <= planner.INSTALL_SHARD_SIZE
    # every shard places the whole plan first: a dependency may be another shard's
    assert all(sorted(s['overlay'].split()) == sorted(files) for s in shards)


def test_the_jobs_receive_each_platforms_overlay_once(monkeypatch):
    """The plan's job outputs are capped at 1 MiB; the overlay is not repeated per shard."""
    monkeypatch.setattr(planner, 'supported_platforms', lambda src: {'linux'})
    files = {f'pkgs/p/p{i:03}.lua': pkg() for i in range(planner.INSTALL_SHARD_SIZE * 2 + 1)}
    p = planner.plan(sorted(files), {}, files, PROFILES)
    matrix, overlays = planner.job_matrix(p['install_matrix'])
    assert len(matrix['include']) == 3
    assert all('overlay' not in e for e in matrix['include'])
    assert sorted(overlays['linux'].split()) == sorted(files)
    # what the jobs read is what the plan says, entry for entry
    for job, planned in zip(matrix['include'], p['install_matrix']['include']):
        assert overlays[job['platform']] == planned['overlay']
        assert job == {k: v for k, v in planned.items() if k != 'overlay'}
    test = yaml.safe_load((ROOT / '.github/workflows/ci-test.yml').read_text())
    steps = test['jobs']['install']['steps']
    overlay_env = [s['env']['OVERLAY'] for s in steps if 'OVERLAY' in s.get('env', {})]
    assert overlay_env and all('inputs.overlays' in v for v in overlay_env)
    ci = yaml.safe_load((ROOT / '.github/workflows/ci.yml').read_text())
    assert ci['jobs']['install']['with']['overlays'] == '${{ needs.plan.outputs.overlays }}'


def test_the_edited_recipes_are_named_once_for_their_own_tests(monkeypatch):
    """A recipe the change edits runs its lifecycle and verify tests; one it only reaches does not."""
    monkeypatch.setattr(planner, 'supported_platforms', lambda src: {'linux'})
    before = {'pkgs/a/a.lua': pkg(), 'pkgs/b/b.lua': 'package = { name = "b", deps = {"a"} }'}
    after = dict(before, **{'pkgs/a/a.lua': pkg() + '\n-- changed\nfunction install() return true end\n'})
    p = planner.plan(['pkgs/a/a.lua'], before, after, PROFILES)
    entries = p['install_matrix']['include']
    assert [e['edited'] for e in entries] == ['pkgs/a/a.lua']
    assert sorted(entries[0]['files'].split()) == ['pkgs/a/a.lua', 'pkgs/b/b.lua']


def test_an_edited_recipe_is_tested_under_the_name_the_install_step_registered():
    """A declared namespace is the recipe's name; a name the home does not know refreshes the index."""
    recipes = module('recipe-tests')
    assert recipes.name_of('pkgs/f/fontconfig-user-moyingji.lua', 'config') == 'config:fontconfig-user-moyingji'
    assert recipes.name_of('pkgs/d/dbpp.lua', 'farnaherry') == 'farnaherry:dbpp'
    assert recipes.name_of('pkgs/luban/luban-core.lua', 'subos') == 'luban:luban-core'
    assert recipes.name_of('pkgs/g/genact.lua', '').split(':')[0] in ('xim', 'local')
    # Install step: "skip (install/uninstall not asserted for namespace='config')".
    assert recipes.main(['pkgs/f/fontconfig-user-moyingji.lua']) == 0
    # And "skip (ci.install = false: ...)": nothing is installed, nothing fails.
    assert recipes.main(['pkgs/w/wsl-ubuntu.lua']) == 0


def test_a_small_install_plan_is_one_unnamed_job(monkeypatch):
    monkeypatch.setattr(planner, 'supported_platforms', lambda src: {'linux'})
    p = planner.plan(['pkgs/a/a.lua'], {}, {'pkgs/a/a.lua': pkg()}, PROFILES)
    assert 'shard' not in p['install_matrix']['include'][0]


def versioned(entries, hook='return true'):
    """A provider whose linux table holds `entries` (version -> body) and an install hook."""
    rows = ''.join(f'            ["{v}"] = {{ {body} }},\n' for v, body in entries.items())
    return ('package = {\n    name = "a",\n    keywords = {"a"},\n    xpm = {\n        linux = {\n'
            + rows + '        },\n    },\n}\nfunction install() ' + hook + ' end\n')


def test_a_bare_word_outside_deps_is_not_a_dependency():
    # "desktop" and "luban" in keyword lists planned seventy packages for one mcpp version (#1094).
    files = {'pkgs/a/a.lua': pkg(), 'pkgs/b/b.lua': 'package = {name="b", keywords = {"a"}, deps = {}}\n',
             'pkgs/c/c.lua': pkg('"a"'), 'pkgs/d/d.lua': 'package = {name="d"}\nlocal p = pkginfo.dep_install_dir("xim:a")\n'}
    assert planner.affected(['pkgs/a/a.lua'], files, files) == ['pkgs/a/a.lua', 'pkgs/c/c.lua', 'pkgs/d/d.lua']


def test_an_appended_version_leaves_consumers_of_other_versions():
    before = {'pkgs/a/a.lua': versioned({'latest': 'ref = "1"', '1': 'sha256 = "x"'}),
              'pkgs/p/p.lua': pkg('"xim:a@1"'), 'pkgs/u/u.lua': pkg('"xim:a"'), 'pkgs/r/r.lua': pkg('"xim:a@>=1"')}
    after = dict(before, **{'pkgs/a/a.lua': versioned({'latest': 'ref = "2"', '1': 'sha256 = "x"', '2': 'sha256 = "y"'})})
    assert planner.affected(['pkgs/a/a.lua'], before, after) == ['pkgs/a/a.lua', 'pkgs/r/r.lua', 'pkgs/u/u.lua']


def test_a_pinned_version_changed_or_a_hook_changed_reaches_its_consumers():
    base = {'pkgs/a/a.lua': versioned({'1': 'sha256 = "x"', '2': 'sha256 = "y"'}), 'pkgs/p/p.lua': pkg('"xim:a@1"')}
    entry = dict(base, **{'pkgs/a/a.lua': versioned({'1': 'sha256 = "z"', '2': 'sha256 = "y"'})})
    hook = dict(base, **{'pkgs/a/a.lua': versioned({'1': 'sha256 = "x"', '2': 'sha256 = "y"'}, 'return false')})
    removed = dict(base, **{'pkgs/a/a.lua': versioned({'2': 'sha256 = "y"'})})
    for after in (entry, hook, removed):
        assert planner.affected(['pkgs/a/a.lua'], base, after) == ['pkgs/a/a.lua', 'pkgs/p/p.lua']


def test_a_consumer_reached_through_another_is_wholly_changed():
    files = {'libs/x.lua': '', 'pkgs/a/a.lua': versioned({'1': ''}, 'import("xim.pkgindex.x")'),
             'pkgs/p/p.lua': pkg('"xim:a@1"')}
    assert planner.affected(['libs/x.lua'], files, files) == ['pkgs/a/a.lua', 'pkgs/p/p.lua']


def test_a_name_of_two_recipes_reaches_the_consumers_of_both():
    files = {'pkgs/x/xdesk.lua': pkg(), 'pkgs/luban/xdesk.lua': pkg(), 'pkgs/c/c.lua': pkg('"xim:xdesk"')}
    assert planner.affected(['pkgs/x/xdesk.lua'], files, files) == ['pkgs/c/c.lua', 'pkgs/x/xdesk.lua']
    assert planner.affected(['pkgs/luban/xdesk.lua'], files, files) == ['pkgs/c/c.lua', 'pkgs/luban/xdesk.lua']


def test_direct_only_profile_ignores_dependency_expansion(monkeypatch):
    # #1144: one claude version bump planned the luban acceptance suite
    # (40min workspace + 2x60min editions) because luban recipes depend on
    # claude. direct_only fires on the directly edited files only; the
    # deliberate publication route is the workflow's workflow_dispatch.
    monkeypatch.setattr(planner, 'supported_platforms', lambda src: set())
    files = {'pkgs/c/claude.lua': versioned({'latest': 'ref = "2"', '2': 'sha256 = "y"'}),
             'pkgs/luban/agent-workspace.lua': pkg('"xim:claude"')}
    p = planner.plan(['pkgs/c/claude.lua'], {}, files, PROFILES)
    assert 'pkgs/luban/agent-workspace.lua' in p['packages']
    assert not p['flags']['luban_agent_workspace']
    p = planner.plan(['pkgs/luban/agent-workspace.lua'], {}, files, PROFILES)
    assert p['flags']['luban_agent_workspace']


def test_direct_only_profile_keeps_manual_dispatch():
    d, on = workflow(PROFILES['luban_agent_workspace']['workflow'])
    assert 'workflow_dispatch' in on


def test_the_gate_reads_the_needs_from_a_file_not_a_variable():
    """A large plan's needs are over the 128 KiB one variable holds: bash would not start."""
    steps = yaml.safe_load((ROOT / '.github/workflows/ci.yml').read_text())['jobs']['required']['steps']
    gate_step = next(s for s in steps if 'ci-required.py' in s.get('run', ''))
    assert 'toJSON(needs)' not in json.dumps(gate_step.get('env', {}))
    assert "<<'NEEDS_JSON'" in gate_step['run'] and '${{ toJSON(needs) }}' in gate_step['run']
    # The script the runner writes: the expression's value, then the delimiter alone.
    needs = {'plan': {'result': 'success', 'outputs': {'install': 'true', 'matrix': 'x' * 200000}},
             'install': {'result': 'success', 'outputs': {}}}
    script = gate_step['run'].replace('${{ toJSON(needs) }}', json.dumps(needs, indent=2))
    script = script.replace('"$RUNNER_TEMP', '"$TMPDIR_GATE').replace('.github/scripts', str(ROOT / '.github/scripts'))
    import os, tempfile
    with tempfile.TemporaryDirectory() as tmp:
        # The runner writes the step to a file and runs it, as here.
        path = Path(tmp) / 'gate.sh'
        path.write_text(script)
        result = subprocess.run(['bash', str(path)], env=dict(os.environ, TMPDIR_GATE=tmp),
                                capture_output=True, text=True)
    assert result.returncode == 0, result.stdout + result.stderr
    assert 'Every planned validation succeeded' in result.stdout
