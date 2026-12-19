#!/usr/bin/env python3
"""Reuse a successful same-repository native run with identical source builders."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess

UNCHANGED_BUILDERS = ['.agents/tools/build-linux-aarch64-deps.sh', '.agents/tools/build-llvm-subpkg.sh']
# Builder revisions reviewed as reaching no path of the linux-aarch64 closure,
# by blob: the source run's builder -> the revisions that stand for it here.
# Exact blobs, so any further change fails closed again; a source build of a
# changed builder is not byte-identical (measured: run 50522021644 rebuilt every
# archive of the closure under other digests), so the pinned archives stay the
# published ones and the builder is compared by what it builds.
EQUIVALENT_BUILDERS = {
    '.agents/tools/build-llvm-subpkg.sh': {
        # The platform check accepts windows:aarch64 (the Windows ARM64 carve of
        # tools/res/build.sh); one case arm, no linux branch changes.
        'c69def45061405ad98124c3d48ebcfa60545b84c': {'044b4e4973bf1ecf0334c41401e8826bdd6a8e7e'},
    },
}
# glibc's builder moved from .agents/tools/graphics to tools/res/graphics when
# res-build took it over; a commit before the move keeps it at the old path.
GLIBC_BUILDER_ROOTS = ('tools/res/graphics', '.agents/tools/graphics')


def _blobs(commit, *paths):
    out = subprocess.run(['git', 'ls-tree', '-r', commit, '--', *paths],
                         capture_output=True, text=True, check=True).stdout
    return {line.split('\t', 1)[1]: line.split()[2] for line in out.splitlines()}


def glibc_builder(commit):
    """build-glibc.sh and the glibc patches it applies, by name, wherever the
    commit keeps them."""
    for root in GLIBC_BUILDER_ROOTS:
        found = _blobs(commit, f'{root}/build-glibc.sh', f'{root}/patches')
        named = {path[len(root) + 1:]: blob for path, blob in found.items()
                 if path == f'{root}/build-glibc.sh' or Path(path).name.startswith('glibc-')}
        if 'build-glibc.sh' in named:
            return named
    raise ValueError(f'commit {commit} has no glibc builder')


def require_unchanged_builders(commit, paths, glibc):
    """The builders a reused run used are the ones here, compared by content:
    the given paths, and glibc's builder and patches when glibc is reused. A
    revision EQUIVALENT_BUILDERS names for the source's is the same builder."""
    if paths:
        then, now = _blobs(commit, *paths), _blobs('HEAD', *paths)
        changed = [p for p in paths if then.get(p) != now.get(p)
                   and now.get(p) not in EQUIVALENT_BUILDERS.get(p, {}).get(then.get(p), set())]
        if changed:
            raise ValueError(f'a builder changed since {commit}: {", ".join(changed)}')
    if glibc and glibc_builder(commit) != glibc_builder('HEAD'):
        raise ValueError(f'the glibc builder or its patches changed since {commit}')


def validate(run, repository, workflow='.github/workflows/llvm-linux-aarch64.yml'):
    if run.get('conclusion') != 'success' or run.get('status') != 'completed':
        raise ValueError('source native run has not completed successfully')
    if run.get('repository', {}).get('full_name') != repository or run.get('head_repository', {}).get('full_name') != repository:
        raise ValueError('source native run must belong to the same repository, including its head')
    if run.get('path') != workflow:
        raise ValueError('source run does not use the native closure workflow')
    sha = run.get('head_sha', '')
    if not re.fullmatch('[0-9a-f]{40}', sha):
        raise ValueError('invalid source commit')
    return sha


def ensure_commit(sha):
    if not re.fullmatch('[0-9a-f]{40}', sha):
        raise ValueError('invalid provenance commit')
    if subprocess.run(['git', 'cat-file', '-e', sha + '^{commit}'],
                      stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode:
        # Exact objects only; no branch/tag ref is rewritten. A bounded
        # history is sufficient for the reviewed source chain; otherwise
        # ancestry cannot be established and admission fails closed.
        subprocess.run(['git', 'fetch', '--no-tags', '--no-write-fetch-head',
                        '--depth=256', 'origin', sha], check=True, timeout=120)


def ancestor(source, target):
    return subprocess.run(['git', 'merge-base', '--is-ancestor', source, target],
                          stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode == 0


def validate_source_history(source_sha, repository):
    ensure_commit(source_sha)
    if ancestor(source_sha, 'HEAD'):
        return
    associated = json.loads(subprocess.check_output(['gh', 'api',
        f'repos/{repository}/commits/{source_sha}/pulls'], text=True))
    for summary in associated:
        number = summary.get('number')
        if not isinstance(number, int) or isinstance(number, bool) or number <= 0:
            continue
        pr = json.loads(subprocess.check_output(['gh', 'api',
            f'repos/{repository}/pulls/{number}'], text=True))
        if (pr.get('merged') is not True
                or pr.get('base', {}).get('repo', {}).get('full_name') != repository
                or pr.get('head', {}).get('repo', {}).get('full_name') != repository):
            continue
        head_sha = pr.get('head', {}).get('sha', '')
        merge_sha = pr.get('merge_commit_sha', '')
        if not all(re.fullmatch('[0-9a-f]{40}', value) for value in (head_sha, merge_sha)):
            continue
        ensure_commit(head_sha)
        ensure_commit(merge_sha)
        if not ancestor(source_sha, head_sha) or not ancestor(merge_sha, 'HEAD'):
            continue
        source_tree = subprocess.check_output(['git', 'rev-parse', head_sha + '^{tree}'], text=True).strip()
        merged_tree = subprocess.check_output(['git', 'rev-parse', merge_sha + '^{tree}'], text=True).strip()
        if source_tree != merged_tree:
            continue
        print(f'Validated source history through merged {repository}#{number}: '
              f'head {head_sha}, equivalent merge tree {merge_sha}.', flush=True)
        return
    raise ValueError('source is neither a HEAD ancestor nor a tree-equivalent authenticated merged PR source')



# Exact archived identities from the successful native source closure. This
# exception permits replacement of glibc only, never a builder mismatch for
# LLVM/dependencies or an arbitrary previously successful artifact.
UNCHANGED_ARCHIVES = {'gcc-runtime-15.1.0-linux-aarch64.tar.gz': '86aed3a2f78f623c48fa0dffa0eb377d405343ee5c733ee96f38f598e87d8b6e', 'libxml2-2.13.5-linux-aarch64.tar.gz': '723f97d01c6a7618ace30842e1a03cfbd99965a340c1df263d31ba217cfd1cee', 'linux-headers-5.11.1-linux-aarch64.tar.gz': 'ffb294cc183e9ddb87af3411364ba09c9724390494c2f271a81e98a3d6ccfbd7', 'llvm-23.1.3-linux-aarch64.tar.gz': '8a4697b6f22703c1fb8d808a0ef6022f3a9e9111a70e7a02009b7814bdbe46a9', 'llvm-tools-23.1.3-linux-aarch64.tar.gz': 'e9c3675a170d6f1aaa21ee2fd9c8ba7c67813aab4721d87772f45a83c0c89ad2', 'zlib-1.3.1-linux-aarch64.tar.gz': '84605519e53f272c998a92bf806abace459b10937037f27e4b993d9d161546b5', 'llvm-23.1.3-linux-aarch64.tar.xz': 'fb763a21041d27ea6058df64e42dfb26456517e51f943e7caff8bed5310aa4c3', 'llvm-tools-23.1.3-linux-aarch64.tar.xz': '39357154fcfaec5e8a12ab649814d1e05c167389311feff70c8c2a0bf30d0282'}

def verify_unchanged_archives(directory, legacy_runtime=True):
    archives = {p.name for p in directory.iterdir() if p.name.endswith(('.tar.gz', '.tar.xz'))}
    expected = set(UNCHANGED_ARCHIVES) | ({'glibc-2.44.3-r1-linux-aarch64.tar.gz'} if legacy_runtime else set())
    if archives != expected:
        raise ValueError('source archive set is not the exact nine-archive closure')
    for name, expected in UNCHANGED_ARCHIVES.items():
        file = directory / name
        with file.open('rb') as stream:
            actual = hashlib.file_digest(stream, 'sha256').hexdigest()
        if actual != expected:
            raise ValueError(f'unchanged source archive identity differs: {name}')


def recover_published_archives(directory, source_run, source_sha):
    """Recover expired transport artifacts, preserving every pinned identity.

    Source-run validation, ancestry and builder equality happen before this
    function. These are the exact eight already-admitted archives, never
    latest or rebuilt substitutes. Native admission still runs afterwards.
    """
    coordinates = {
        'gcc-runtime': ('gcc-runtime', '15.1.0'),
        'libxml2': ('libxml2', '2.13.5'),
        'linux-headers': ('linux-headers', '5.11.1'),
        'llvm-tools': ('llvm', '23.1.3'),
        'llvm': ('llvm', '23.1.3'),
        'zlib': ('zlib', '1.3.1'),
    }
    recovered = []
    for name, digest in UNCHANGED_ARCHIVES.items():
        prefix = name.split('-linux-aarch64.', 1)[0]
        matches = [(repo, version) for pkg, (repo, version) in coordinates.items()
                   if prefix == pkg + '-' + version]
        if len(matches) != 1:
            raise ValueError('unrecognized pinned archive coordinate: ' + name)
        repo, version = matches[0]
        url = f'https://github.com/xlings-res/{repo}/releases/download/{version}/{name}'
        target = directory / name
        subprocess.run(['curl', '-fL', '--retry', '3', '-o', str(target), url], check=True)
        with target.open('rb') as stream:
            actual = hashlib.file_digest(stream, 'sha256').hexdigest()
        if actual != digest:
            raise ValueError('published archive differs from admitted source: ' + name)
        recovered.append({'archive': name, 'url': url, 'sha256': actual})
    verify_unchanged_archives(directory, legacy_runtime=False)
    (directory / 'PUBLISHED-ARCHIVE-REUSE.json').write_text(json.dumps({
        'reason': 'source transport artifact expired or absent',
        'source_run_id': source_run, 'source_commit': source_sha,
        'archives': recovered, 'admission': 'fresh native gates still required',
    }, indent=2) + '\n')


def validate_glibc_derivation(revision, name, digest, proof, ledger, derived=None):
    """Bind the active revision to the reviewed native r3 build, fail closed."""
    source_name = 'glibc-2.44.3-r3-linux-aarch64.tar.gz'
    source_digest = proof.get('archives', {}).get(source_name)
    if (proof.get('status') != 'native-build-and-mirrors-passed'
            or not source_digest or ledger.get('archives', {}).get(source_name) != source_digest
            or (proof.get('source_run_id'), proof.get('source_commit')) != (
                ledger.get('source_run_id'), ledger.get('source_commit'))):
        raise ValueError('published glibc identity differs from the native source ledger')
    if revision == '3' and (name, digest) == (source_name, source_digest):
        return
    if revision == '4' and derived:
        origin = derived.get('derived_from', {})
        if (derived.get('revision') == 4 and derived.get('status') == 'derived-and-mirrors-passed'
                and derived.get('archives', {}).get(name) == digest
                and name == 'glibc-2.44.3-r4-linux-aarch64.tar.gz'
                and origin.get('revision') == 3
                and origin.get('admission') == '2026-10-08-glibc-r3-resource-admission.json'
                and origin.get('tool') == '.agents/tools/dereference-hard-links.py'
                and origin.get('archives', {}).get(source_name) == source_digest):
            return
    raise ValueError('published glibc revision has no authenticated native derivation')


def replace_published_glibc(directory, source_run, source_sha):
    # Execute the actual recipe metadata contract, rather than approximating
    # Lua or release URL expansion in a second parser.
    values = subprocess.check_output(['lua5.4', 'tests/lua/glibc_metadata_harness.lua',
        'pkgs/g/glibc.lua', 'aarch64'], text=True).strip().split('\t')
    loader, abi, revision, version, digest, global_url, cn_url, _ = values
    # The asset's revision, not the recipe's: a recipe revision may change
    # only the hooks and keep the asset (revision 5 installs revision 4's).
    asset = re.fullmatch(r'https://github\.com/xlings-res/glibc/releases/download/'
                         r'2\.44\.3-r([0-9]+)/glibc-2\.44\.3-r\1-linux-aarch64\.tar\.gz', global_url)
    if not asset:
        raise ValueError(f'the recipe (revision {revision}) names no glibc 2.44.3 release asset')
    asset_revision = asset.group(1)
    if asset_revision not in ('3', '4', '6'):
        raise ValueError('only admitted published glibc assets of revisions 3, 4 and 6 are supported')
    name = f'glibc-2.44.3-r{asset_revision}-linux-aarch64.tar.gz'
    if (loader, abi, revision, version) != ('lib64/ld-linux-aarch64.so.1',
            'linux-aarch64-glibc', revision, '2.44.3'):
        raise ValueError('published glibc replacement requires the exact ARM64 runtime contract')
    tag = f'2.44.3-r{asset_revision}'
    expected_url = f'https://github.com/xlings-res/glibc/releases/download/{tag}/{name}'
    if global_url != expected_url or cn_url != expected_url.replace('github.com', 'gitcode.com'):
        raise ValueError('unexpected published glibc route')
    release = json.loads(subprocess.check_output(['gh', 'api',
        f'repos/xlings-res/glibc/releases/tags/{tag}'], text=True))
    asset = next(a for a in release['assets'] if a['name'] == name)
    if asset.get('digest') != 'sha256:' + digest:
        raise ValueError('published glibc recipe and release digest differ')
    if asset_revision == '6':
        # Revision 6 is built by tools/res/graphics/build-glibc.sh (workflow
        # glibc-build.yml) on a native runner, not derived from the revision 3
        # source run: its identity is the admission record committed with the
        # recipe, which the release's own digest must match above.
        record = json.loads(Path('.agents/docs/2026-12-09-glibc-r6-resource-admission.json').read_text())
        published = next((a for a in record.get('global_api_resources', []) if a.get('archive') == name), None)
        if (record.get('revision') != 6 or record.get('status') != 'built-and-mirrors-passed'
                or record.get('archives', {}).get(name) != digest
                or not published or published.get('sha256') != digest or published.get('url') != global_url):
            raise ValueError('published glibc revision 6 differs from its admission record')
        origin = {'head_sha': source_sha, 'id': record.get('global_release_id')}
    else:
        proof_path = '.agents/docs/2026-10-08-glibc-r3-resource-admission.json'
        proof = json.loads(Path(proof_path).read_text())
        ledger = json.loads(Path('.agents/docs/2026-10-08-glibc-r3-source-build.json').read_text())
        derived = json.loads(Path('.agents/docs/2026-10-10-glibc-r4-resource-admission.json').read_text()) if asset_revision == '4' else None
        validate_glibc_derivation(asset_revision, name, digest, proof, ledger, derived)
        origin_id, origin_sha = str(proof['source_run_id']), proof['source_commit']
        if not re.fullmatch('[0-9]+', origin_id) or not re.fullmatch('[0-9a-f]{40}', origin_sha):
            raise ValueError('invalid published glibc source identity')
        origin = json.loads(subprocess.check_output(['gh', 'api',
            f'repos/openxlings/xim-pkgindex/actions/runs/{origin_id}'], text=True))
        if (origin.get('conclusion'), origin.get('status'), origin.get('path'), origin.get('head_sha'),
                origin.get('repository', {}).get('full_name'), origin.get('head_repository', {}).get('full_name')) != (
                'success', 'completed', '.github/workflows/glibc-root-runtime.yml', origin_sha,
                'openxlings/xim-pkgindex', 'openxlings/xim-pkgindex'):
            raise ValueError('published glibc source build evidence differs')
        validate_source_history(origin_sha, 'openxlings/xim-pkgindex')
        require_unchanged_builders(origin_sha, [], glibc=True)
    checks = []
    for mirror, url in [('GLOBAL', global_url), ('CN', cn_url)]:
        target = directory / (name + '.' + mirror + '.verified')
        subprocess.run(['curl', '-fL', '--retry', '3', '-o', str(target), url], check=True)
        with target.open('rb') as stream:
            actual = hashlib.file_digest(stream, 'sha256').hexdigest()
        if actual != digest or target.stat().st_size != asset['size']:
            raise ValueError(f'published glibc {mirror} bytes differ')
        checks.append({'mirror': mirror, 'url': url, 'sha256': actual, 'size': target.stat().st_size})
    # Preserve original provenance outside the new active nine-archive closure.
    history = directory / 'source-history'
    history.mkdir()
    for file in list(directory.iterdir()):
        if file.name.startswith('glibc-2.44.3-r1-linux-aarch64.tar.gz') or file.name in ('SHA256SUMS', 'BUILD-ADMISSION.json'):
            file.rename(history / file.name)
    (directory / (name + '.GLOBAL.verified')).rename(directory / name)
    (directory / (name + '.CN.verified')).unlink()
    subprocess.run(['python3', '.agents/tools/check-glibc-data-inventory.py', str(directory/name),
                    '--arch', 'aarch64', '--revision', asset_revision], check=True)
    archives = dict(UNCHANGED_ARCHIVES, **{name: digest})
    for archive, checksum in archives.items():
        (directory / (archive + '.sha256')).write_text(f'{checksum}  {archive}\n')
    (directory / 'SHA256SUMS').write_text(''.join(f'{h}  {n}\n' for n,h in sorted(archives.items())))
    (directory / 'PUBLISHED-GLIBC-REUSE.json').write_text(json.dumps({
        'mode': 'published-glibc-only', 'source_run_id': source_run, 'source_commit': source_sha,
        'unchanged_archives': UNCHANGED_ARCHIVES,
        'published_glibc': {'archive': name, 'tag': release['tag_name'], 'release_id': release['id'],
            'source_commit': origin['head_sha'], 'source_run_id': origin['id'], 'mirror_checks': checks},
        'admission': 'fresh native gates required; this provenance is not admission',
    }, indent=2) + '\n')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('run_id')
    parser.add_argument('directory', type=Path)
    parser.add_argument('--published-glibc-only', action='store_true')
    args = parser.parse_args()
    if not re.fullmatch('[0-9]+', args.run_id):
        raise ValueError('source run id must contain only digits')
    repository = os.environ['GITHUB_REPOSITORY']
    run = json.loads(subprocess.check_output(['gh', 'api', f'repos/{repository}/actions/runs/{args.run_id}'], text=True))
    sha = validate(run, repository)
    validate_source_history(sha, repository)
    require_unchanged_builders(sha, UNCHANGED_BUILDERS, glibc=not args.published_glibc_only)
    print(f'Reusing successful native run {args.run_id}, commit {sha}; mode='
          f'{"published-glibc-only" if args.published_glibc_only else "identical-builders"}.', flush=True)
    args.directory.mkdir(parents=True, exist_ok=True)
    artifacts = json.loads(subprocess.check_output(['gh', 'api',
        f'repos/{repository}/actions/runs/{args.run_id}/artifacts?per_page=100'], text=True))
    available = any(a.get('name') == 'llvm2313-linux-aarch64-assets' and not a.get('expired', True)
                    for a in artifacts['artifacts'])
    if available:
        subprocess.run(['gh', 'run', 'download', args.run_id, '--repo', repository,
                        '--name', 'llvm2313-linux-aarch64-assets', '--dir', str(args.directory)], check=True)
        subprocess.run(['sha256sum', '-c', 'SHA256SUMS'], cwd=args.directory, check=True)
        if args.published_glibc_only:
            verify_unchanged_archives(args.directory)
    elif args.published_glibc_only:
        recover_published_archives(args.directory, args.run_id, sha)
    else:
        raise ValueError('source artifact expired; exact legacy closure cannot be recovered')
    if args.published_glibc_only:
        replace_published_glibc(args.directory, args.run_id, sha)
    with open(os.environ['GITHUB_ENV'], 'a') as env:
        env.write(f'ADMISSION_SOURCE_COMMIT={sha}\nADMISSION_SOURCE_RUN_ID={args.run_id}\n')
    # The current native runner repeats all admission gates, including default
    # G1 data. Source-run hashes/provenance alone never authorize publication.


if __name__ == '__main__':
    main()
