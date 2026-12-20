"""Fetch source-pinned WebRTC build prerequisites, without reusing an older SDK."""
from pathlib import Path
import argparse, ast, concurrent.futures, hashlib, json, re, subprocess

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT/'_sources/signal-webrtc-7871k/src'
COMMIT = '4b0e77c26cef9905817a2e78cd60e61bde18afa0'
RINGRTC = 'a1d2ffed1de6ac5b22458a3dced8374513cc44f8'

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--evidence', type=Path, required=True)
    p.add_argument('--phase', choices=['scaffold','all-git'], default='scaffold')
    p.add_argument('--jobs', type=int, default=2)
    a = p.parse_args(); assert 1 <= a.jobs <= 2
    out = a.evidence.resolve(); out.mkdir(parents=True, exist_ok=False)
    assert subprocess.check_output(['git','-C',str(SOURCE),'rev-parse','HEAD'],text=True).strip() == COMMIT
    assert subprocess.check_output(['git','-C',str(ROOT/'_sources/ringrtc-v2720'),'rev-parse','HEAD'],text=True).strip() == RINGRTC
    deps = (SOURCE/'DEPS').read_text(encoding='utf8')
    values = {}
    context = {'__builtins__':{}, 'Str':str, 'Var':lambda name:values['vars'][name]}
    for node in ast.parse(deps).body:
        if isinstance(node,ast.Assign) and isinstance(node.targets[0],ast.Name) and node.targets[0].id in ('vars','deps'):
            # Only literal DEPS data and the standard Var/Str constructors.
            for element in ast.walk(node.value):
                if isinstance(element,(ast.Attribute,ast.Lambda,ast.NamedExpr,ast.ListComp,ast.DictComp)):
                    raise ValueError('Unexpected executable DEPS data')
                if isinstance(element,ast.Call):
                    assert isinstance(element.func,ast.Name) and element.func.id in ('Var','Str')
            values[node.targets[0].id] = eval(compile(ast.Expression(node.value),'<pinned-DEPS>','eval'),context)
    rows = []
    for path, definition in values['deps'].items():
        url = definition if isinstance(definition,str) else definition.get('url','') if isinstance(definition,dict) else ''
        if isinstance(url,str) and re.search(r'@[0-9a-f]{40}$',url):
            origin, commit = url.rsplit('@',1)
            rows.append({'path':path,'url':origin,'commit':commit,
                         'condition':definition.get('condition') if isinstance(definition,dict) else None})
    (out/'git-dependencies.json').write_text(json.dumps(rows,indent=2),encoding='utf8')
    (out/'DEPS').write_text(deps,encoding='utf8')
    scaffolds = ['src/build','src/buildtools','src/third_party','src/testing','src/tools']
    selected = [row for row in rows if row['path'] in scaffolds] if a.phase == 'scaffold' else rows
    report = {'passed':False,'sourcePreparationOnly':True,'sdkBuildPassed':False,'agentResult':False,
              'webrtcTag':'7871k','webrtcCommit':COMMIT,'ringrtcCommit':RINGRTC,'phase':a.phase,
              'depsSha256':hashlib.sha256((SOURCE/'DEPS').read_bytes()).hexdigest(),'results':[]}
    def fetch(row):
        target = (SOURCE.parent/row['path']).resolve()
        assert target.is_relative_to(SOURCE) and target != SOURCE
        directory = out/row['path'].replace('/','_'); directory.mkdir()
        result = dict(row,passed=False)
        def git(*args):
            with (directory/'git.log').open('a',encoding='utf8') as log:
                command = ['git','-c','http.proxy=','-c','http.sslBackend=openssl',*map(str,args)]
                value = subprocess.run(command,stdout=log,stderr=subprocess.STDOUT,timeout=900)
            if value.returncode: raise RuntimeError(f'git exited {value.returncode}; see {directory.name}/git.log')
        try:
            target.mkdir(parents=True,exist_ok=True)
            if not (target/'.git').exists():
                git('init',target)
                git('-C',target,'remote','add','origin',row['url'])
            actual_origin = subprocess.check_output(['git','-C',str(target),'remote','get-url','origin'],text=True).strip()
            assert actual_origin == row['url']
            head = subprocess.run(['git','-C',str(target),'rev-parse','HEAD'],capture_output=True,text=True)
            if head.returncode == 0 and head.stdout.strip() == row['commit']:
                assert not subprocess.check_output(['git','-C',str(target),'diff','--name-only'],text=True).strip()
                result['reusedVerifiedCommit'] = True
            else:
                git('-C',target,'fetch','--depth=1','origin',row['commit'])
                git('-C',target,'checkout','--detach',row['commit'])
            assert subprocess.check_output(['git','-C',str(target),'rev-parse','HEAD'],text=True).strip() == row['commit']
            result['passed'] = True
        except Exception as error: result['error'] = str(error)
        return result
    # Parent repositories must exist before nested source repositories are fetched.
    stages = [[row for row in selected if row['path'] in scaffolds],
              [row for row in selected if row['path'] not in scaffolds]]
    for stage in stages:
        with concurrent.futures.ThreadPoolExecutor(max_workers=a.jobs) as pool:
            for result in pool.map(fetch,stage):
                report['results'].append(result)
                (out/'progress.json').write_text(json.dumps(report,indent=2),encoding='utf8')
                print(json.dumps({'path':result['path'],'passed':result['passed'],'error':result.get('error')}),flush=True)
    report['passed'] = all(result['passed'] for result in report['results']) and bool(report['results'])
    (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    return 0 if report['passed'] else 1

if __name__ == '__main__': raise SystemExit(main())
