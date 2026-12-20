"""Fetch only accepted-task Android release snapshots into an ignored bare cache.

No checkout, build, device operation or agent run. Use --project to acquire one
project at a time. Existing task refs and commits are never rewritten.
"""
from pathlib import Path
import argparse
import json
import os
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'audits/full_client_inventory_20261210'
CACHE = ROOT / '_sources/full_client_inventory'
ENV = dict(os.environ, HTTP_PROXY='', HTTPS_PROXY='', ALL_PROXY='',
           http_proxy='', https_proxy='', all_proxy='', GIT_TERMINAL_PROMPT='0')

def git(repo, *args, check=True):
    result = subprocess.run(['git', '-c', 'http.proxy=', '-c', 'http.sslBackend=openssl',
                             '-C', str(repo), *args], env=ENV, capture_output=True,
                            text=True, encoding='utf-8', errors='replace')
    if check and result.returncode:
        raise RuntimeError(result.stderr[-3000:])
    return result

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--project', required=True)
    args = parser.parse_args()
    source = json.loads((ROOT/'audits/full_app_parity_20261210/inventory.json').read_text(encoding='utf-8'))
    catalogs = json.loads((ROOT/'benchmark_projects/catalog.json').read_text())
    url = next(p['source'] for p in catalogs['projects'] if p['projectId'] == args.project)
    refs = {}
    for task in source['tasks']:
        if task['projectId'] != args.project:
            continue
        for role in ['base', 'final']:
            boundary = task['androidBoundary']
            ref = boundary[role+'Ref']
            item = refs.setdefault(ref, {'ref': ref, 'expectedCommits': [], 'consumers': []})
            commit = boundary.get(role+'Commit')
            if commit and commit not in item['expectedCommits']:
                item['expectedCommits'].append(commit)
            item['consumers'].append({'taskId': task['taskId'], 'role': role,
                                      'arktsProjectPath': task['roles'][role]['projectPath']})
    repo = CACHE/(args.project+'.git')
    repo.parent.mkdir(parents=True, exist_ok=True)
    if not repo.exists():
        subprocess.run(['git','init','--bare',str(repo)], check=True, capture_output=True)
        git(repo, 'remote','add','origin',url)
    # Local bare-cache settings also support lazy retrieval of unusually large sources.
    git(repo,'config','http.proxy','')
    git(repo,'config','http.sslBackend','openssl')
    print(f'{args.project}: fetching {len(refs)} release snapshots',flush=True)
    fetch = git(repo,'fetch','--filter=blob:limit=262144','--depth=1','--no-tags','origin',
                *[f'+refs/tags/{ref}:refs/tags/{ref}' for ref in sorted(refs)],check=False)
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT/(args.project+'-acquisition.log')).write_text(fetch.stderr,encoding='utf-8')
    rows=[]
    for ref,item in sorted(refs.items()):
        result=git(repo,'rev-parse','--verify',f'refs/tags/{ref}^{{commit}}',check=False)
        if result.returncode:
            item.update(status='source_unavailable',error=result.stderr.strip())
        else:
            commit=result.stdout.strip()
            detail=git(repo,'show','-s','--format=%T%n%cI%n%P',commit).stdout.splitlines()
            normalized=[]
            for expected in item['expectedCommits']:
                kind=git(repo,'cat-file','-t',expected,check=False)
                peeled=git(repo,'rev-parse','--verify',expected+'^{commit}',check=False)
                normalized.append({'recordedObject':expected,'objectType':kind.stdout.strip(),
                                   'commit':peeled.stdout.strip() if peeled.returncode==0 else None})
            item.update(commit=commit,tree=detail[0],commitDate=detail[1],
                        tagObject=git(repo,'rev-parse','refs/tags/'+ref).stdout.strip(),
                        normalizedRecordedObjects=normalized,
                        status='verified' if all(v['commit']==commit for v in normalized) else 'commit_mismatch',
                        ancestryNote='Initial depth-1 acquisition did not establish ancestry; after history retrieval consult the project version-relations.json.')
        rows.append(item)
    report={'projectId':args.project,'repository':url,'cachePath':repo.relative_to(ROOT).as_posix(),
            'acquiredOn':'2026-12-10','versions':rows,'fetchExitCode':fetch.returncode,
            'filter':'blob:limit=262144','scope':'All tags referenced by the 38 accepted tasks; no task/canonical modifications.'}
    (OUT/(args.project+'-sources.json')).write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print(f'{args.project}: '+str({s:sum(v["status"]==s for v in rows) for s in {v["status"] for v in rows}}),flush=True)
    if any(v['status']!='verified' for v in rows):
        raise SystemExit(1)

if __name__=='__main__':
    main()
