"""Materialize a pinned Element X Android reference from the local inventory cache."""

import argparse
import hashlib
import json
import subprocess
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / '_sources'
CACHE = SOURCES / 'full_client_inventory/element-x-android.git'
INVENTORY = ROOT / 'audits/full_client_inventory_20261210/element-x-android/versions.json'


def git(repository, *args, data=None):
    command = ['git', '--no-lazy-fetch', '-C', str(repository), '-c', 'core.longpaths=true', *args]
    result = subprocess.run(command, input=data, capture_output=True, check=False)
    if result.returncode:
        raise RuntimeError(result.stderr.decode('utf8', errors='replace').strip())
    return result.stdout


def tree(repository, ref):
    paths = {}
    gitlinks = {}
    for record in git(repository, 'ls-tree', '-rz', ref).split(b'\0'):
        if not record:
            continue
        header, path = record.decode('utf8').split('\t', 1)
        _, kind, oid = header.split()
        if kind == 'blob':
            paths[path] = oid
        elif kind == 'commit':
            gitlinks[path] = oid
    return paths, gitlinks


def find_missing_blobs(entries, candidates):
    objects = ('\n'.join(entries.values()) + '\n').encode()
    availability = git(CACHE, 'cat-file', '--batch-check', data=objects).decode().splitlines()
    assert len(availability) == len(entries)
    recovered = {}
    unavailable = []
    for (name, oid), state in zip(entries.items(), availability):
        if not state.endswith(' missing'):
            continue
        for candidate in candidates:
            path = candidate / name
            if not path.is_file():
                continue
            content = path.read_bytes()
            if hashlib.sha1(f'blob {len(content)}\0'.encode() + content).hexdigest() == oid:
                recovered[name] = (oid, path)
                break
        else:
            unavailable.append(name)
    return recovered, unavailable


def main():
    references = {version['ref']: version['commit'] for version in json.loads(INVENTORY.read_bytes())['versions']}
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--ref', choices=references, required=True)
    parser.add_argument('--source', type=Path, help='Unused target directory for the exact checkout')
    parser.add_argument('--reuse-from', type=Path, action='append', default=[])
    parser.add_argument('--evidence', type=Path, required=True)
    args = parser.parse_args()
    expected = references[args.ref]
    target = (args.source or SOURCES / ('elementx-baseline-' + args.ref.replace('.', ''))).resolve()
    evidence = args.evidence.resolve()
    if not target.is_relative_to(SOURCES) or target.exists() or evidence.exists():
        parser.error('Use an unused checkout under _sources and an unused evidence directory')
    assert git(CACHE, 'rev-parse', args.ref + '^{commit}').decode().strip() == expected
    entries, gitlinks = tree(CACHE, expected)
    recovered, unavailable = find_missing_blobs(entries, args.reuse_from)
    if unavailable:
        raise RuntimeError('Missing pinned blobs: ' + ', '.join(unavailable))

    target.mkdir()
    git(target, 'init', '--quiet')
    alternate = target / '.git/objects/info/alternates'
    alternate.write_bytes(((CACHE / 'objects').as_posix() + '\n').encode())
    for key, value in (('core.autocrlf', 'false'), ('filter.lfs.process', ''), ('filter.lfs.smudge', ''),
                       ('filter.lfs.clean', ''), ('filter.lfs.required', 'false')):
        git(target, 'config', '--local', key, value)
    for oid, path in recovered.values():
        assert git(target, 'hash-object', '-w', str(path.resolve())).decode().strip() == oid
    git(target, 'switch', '--detach', expected)
    assert git(target, 'rev-parse', 'HEAD').decode().strip() == expected
    assert not git(target, 'status', '--porcelain')
    evidence.mkdir(parents=True)
    report = {'passed': True, 'projectId': 'element-x-android', 'androidRef': args.ref, 'androidCommit': expected,
              'source': str(target), 'trackedBlobs': len(entries), 'gitlinks': gitlinks,
              'recovered': [{'path': name, 'oid': oid, 'from': str(path.resolve())}
                            for name, (oid, path) in recovered.items()],
              'agentResult': False, 'publishReady': False}
    (evidence / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf8')
    print(json.dumps(report))


if __name__ == '__main__':
    main()
