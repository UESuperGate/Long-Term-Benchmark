"""Inventory accepted Android snapshots without building or changing task contracts.

Outputs exhaustive Git-tree and first-party production-source indexes, plus
reviewable module/package capability units. Static discovery is not a claim of
runtime reachability or full behavioral equivalence. Generated/third-party
implementations are explicit separate dependencies, never assumed migrated.
"""
from pathlib import Path, PurePosixPath
import argparse, collections, gzip, hashlib, json, os, re, subprocess, tomllib
import xml.etree.ElementTree as ET
import yaml

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT/'audits/full_client_inventory_20261210'
ENV = dict(os.environ, HTTP_PROXY='', HTTPS_PROXY='', ALL_PROXY='',
           http_proxy='', https_proxy='', all_proxy='', GIT_TERMINAL_PROMPT='0')
CODE = {'.kt','.java','.cpp','.cc','.c','.h','.hpp','.rs','.js','.jsx','.ts','.tsx'}
EXCLUDED = {'test','tests','androidtest','testfixtures','screenshot','screenshots','benchmark','benchmarks',
            'benchmarkprofile','baselineprofile','baselineprofiles','microbenchmark','macrobenchmark',
            'demo','demos','sample','samples','example','examples','testing','testutils','testapp'}
NS = '{http://schemas.android.com/apk/res/android}'

def read(path):
    return json.loads(path.read_text(encoding='utf-8-sig'))

def dump(path, value):
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(json.dumps(value,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')

def git(repo,*args):
    return subprocess.run(['git','-C',str(repo),*args],env=ENV,check=True,capture_output=True).stdout

def classify(path, kind='blob'):
    parts=PurePosixPath(path).parts
    lower=[p.lower() for p in parts]
    if kind=='commit': return 'submodule'
    if any(p in EXCLUDED or p.startswith('androidtest') for p in lower[:-1]) or path.startswith('libs/mocks/'): return 'test_or_sample'
    if '/src/debug/' in path or '/src/benchmark/' in path: return 'debug_or_benchmark'
    if path.endswith(('build.gradle','build.gradle.kts','settings.gradle','settings.gradle.kts','.toml','.gradle','.gradle.kts','Android.mk','Application.mk','CMakeLists.txt')) or path in {'.gitmodules','gradle.properties'}: return 'build_dependency_configuration'
    if path.startswith(('plugins/','build-logic/','codegen/','anvilcodegen/','fast-lint/','lintchecks/','libs/processors/','libs/fluxc-processor/')) and PurePosixPath(path).suffix.lower() in CODE: return 'build_tool_source'
    if '/jni/' in path and PurePosixPath(path).suffix.lower() in CODE: return 'production_source'
    if '/src/' in path and PurePosixPath(path).suffix.lower() in CODE: return 'production_source'
    if '/src/' in path and path.endswith('AndroidManifest.xml'): return 'production_manifest'
    if '/src/' in path and '/res/' in path: return 'production_resource'
    if '/src/' in path and '/assets/' in path: return 'production_asset'
    if PurePosixPath(path).suffix.lower() in CODE: return 'other_code_requires_review'
    return 'other_tracked_file'

def module_for(path):
    if '/jni/' in path:return path.split('/jni/',1)[0]
    return path.split('/src/',1)[0] if '/src/' in path else str(PurePosixPath(path).parent)

def unit_for(project,path):
    module=module_for(path)
    if project=='element-x-android':
        p=module.split('/')
        return '/'.join(p[:2]) if p[0] in {'features','libraries','services','enterprise'} and len(p)>1 else p[0]
    if project=='signal-android':
        marker='/org/thoughtcrime/securesms/'
        if module=='app' and marker in path:
            parts=path.split(marker,1)[1].split('/')[:-1]
            return 'app/'+(parts[0] if parts else 'application_root')
        return module
    if project=='wordpress-android':
        marker='/org/wordpress/android/'
        if marker in path:
            parts=path.split(marker,1)[1].split('/')[:-1]
            depth=2 if parts and parts[0] in {'ui','support','viewmodel','fluxc','editor','workers'} else 1
            return module+'/'+('/'.join(parts[:depth]) if parts else 'application_root')
        return module
    if project=='wikipedia-android':
        marker='/org/wikipedia/'
        if module=='app' and marker in path:
            parts=path.split(marker,1)[1].split('/')[:-1]
            return 'app/'+(parts[0] if parts else 'application_root')
        return module
    return module

def source_summary(text):
    types=sorted(set(re.findall(r'\b(?:class|interface|object|enum(?:\s+class)?|record)\s+([A-Za-z_$][\w$]*)',text)))
    kotlin=re.findall(r'\bfun\s+(?:<[^>\n]+>\s*)?(?:[\w?.<>]+\.)?([A-Za-z_$][\w$]*)\s*\(',text)
    java=re.findall(r'^\s*(?:public|protected|private)\s+(?:(?:static|final|synchronized|abstract|native|default)\s+)*(?:[\w$.<>?,\[\] ]+)\s+([A-Za-z_$][\w$]*)\s*\(',text,re.M)
    imports=sorted(set(re.findall(r'^\s*import\s+(?:static\s+)?([^;\n]+)',text,re.M)))
    return {'declaredTypesLexical':types,'declaredMethodsLexical':sorted(set(kotlin+java)),
            'imports':imports,'lines':len(text.splitlines()),'gitLfsPointer':text.startswith('version https://git-lfs.github.com/spec/')}

class Blobs:
    def __init__(self,repo):
        self.process=subprocess.Popen(['git','-C',str(repo),'cat-file','--batch'],stdin=subprocess.PIPE,stdout=subprocess.PIPE,env=ENV)
        self.summaries={}
    def text(self,sha):
        self.process.stdin.write((sha+'\n').encode());self.process.stdin.flush()
        head=self.process.stdout.readline().decode().strip().split()
        if len(head)!=3 or head[1]!='blob': raise RuntimeError(f'Cannot read {sha}: {head}')
        raw=self.process.stdout.read(int(head[2]));assert self.process.stdout.read(1)==b'\n'
        return raw.decode('utf-8',errors='replace')
    def summary(self,sha):
        if sha not in self.summaries:self.summaries[sha]=source_summary(self.text(sha))
        return self.summaries[sha]
    def close(self):
        self.process.stdin.close();self.process.wait()

def task_boundaries(project):
    tasks=[]
    for task in read(ROOT/'accepted_tasks.json')['tasks']:
        if task['projectId']!=project: continue
        p=ROOT/task['metadataPath']
        meta=yaml.safe_load(p.read_text(encoding='utf-8-sig')) if p.suffix=='.yaml' else read(p)
        paths=meta.get('evidence',{}).get('productionPaths',[])
        if not paths:
            paths=meta.get('source',{}).get('android_evidence',[])
        # Original YAML tasks often cite concrete types instead of source paths.
        # Keep these as candidate associations, never proof of migrated behavior.
        symbols=sorted(set(re.findall(r'\b[A-Z][A-Za-z0-9_]{9,}\b',' '.join(meta.get('source',{}).get('android_evidence',[]))))) if p.suffix=='.yaml' else []
        tasks.append({'taskId':task['taskId'],'paths':[s.split('/...')[0] for s in paths if '/' in s],
                      'symbols':symbols,'functionalAreas':meta.get('functionalAreas',[]),'metadataPath':task['metadataPath']})
    return tasks

def parse_manifest(path,text):
    try: root=ET.fromstring(text)
    except ET.ParseError as error:return {'path':path,'parseError':str(error)}
    permissions=[];features=[];components=[]
    for node in root.iter():
        tag=node.tag.split('}')[-1]
        if tag.startswith('uses-permission'):permissions.append(node.attrib.get(NS+'name',''))
        if tag=='uses-feature':features.append({k.replace(NS,'android:'):v for k,v in node.attrib.items()})
        if tag in {'activity','activity-alias','service','receiver','provider','application'}:
            components.append({'kind':tag,'attributes':{k.replace(NS,'android:'):v for k,v in node.attrib.items()},
                               'intentActions':[n.attrib.get(NS+'name') for n in node.iter('action')],
                               'intentData':[{k.replace(NS,'android:'):v for k,v in n.attrib.items()} for n in node.iter('data')]})
    return {'path':path,'package':root.attrib.get('package'),'permissions':sorted(set(permissions)),
            'usesFeatures':features,'components':components,'note':'Raw source-set declaration, not merged variant manifest.'}

def main():
    parser=argparse.ArgumentParser();parser.add_argument('--project',required=True);args=parser.parse_args()
    project=args.project;acq=read(OUT/(project+'-sources.json'));repo=ROOT/acq['cachePath'];out=OUT/project;out.mkdir(exist_ok=True)
    blobs=Blobs(repo);boundaries=task_boundaries(project);versions=[];allunits={};prior=None
    source_versions=sorted(acq['versions'],key=lambda v:(v['commitDate'],v['ref']))
    for v in source_versions:
        assert v['status']=='verified',v
        slug=v['ref'].replace('/','__');base=out/slug;base.mkdir(exist_ok=True)
        raw=git(repo,'ls-tree','-rz',v['commit']);tree=[]
        for record in raw.split(b'\0'):
            if not record:continue
            head,name=record.split(b'\t',1);mode,kind,sha=head.decode().split();path=name.decode('utf-8')
            tree.append({'path':path,'mode':mode,'kind':kind,'blob':sha,'classification':classify(path,kind)})
        counts=collections.Counter(x['classification'] for x in tree)
        with gzip.open(base/'git-tree.jsonl.gz','wt',encoding='utf-8') as f:
            for x in tree:f.write(json.dumps(x,ensure_ascii=False)+'\n')
        units={};modules={};manifests=[];configs=[];navigation=[];othercode=[];catalogs=[]
        current={x['path']:x['blob'] for x in tree if x['classification']=='production_source'}
        with gzip.open(base/'production-source-index.jsonl.gz','wt',encoding='utf-8') as f:
            for x in tree:
                category=x['classification'];path=x['path'];sha=x['blob']
                if category=='production_source':
                    unit=unit_for(project,path);module=module_for(path);summary=blobs.summary(sha)
                    f.write(json.dumps({**x,'module':module,'capabilityUnit':unit,**summary},ensure_ascii=False)+'\n')
                    u=units.setdefault(unit,{'id':unit,'modules':set(),'sourceFiles':[],'declaredTypes':set(),'relatedTaskIds':set()})
                    u['modules'].add(module);u['sourceFiles'].append({'path':path,'blob':sha});u['declaredTypes'].update(summary['declaredTypesLexical'])
                    for task in boundaries:
                        if any(path==prefix or path.startswith(prefix.rstrip('/')+'/') for prefix in task['paths']) or set(task['symbols'])&set(summary['declaredTypesLexical']):u['relatedTaskIds'].add(task['taskId'])
                    m=modules.setdefault(module,{'path':module,'productionSourceFiles':0,'sourceSets':set()});m['productionSourceFiles']+=1;m['sourceSets'].add(path.split('/src/',1)[1].split('/')[0] if '/src/' in path else 'jni')
                elif category=='production_manifest':
                    manifests.append({**parse_manifest(path,blobs.text(sha)),'blob':sha})
                elif category=='build_dependency_configuration':
                    text=blobs.text(sha)
                    if path.endswith('.toml'):
                        try:catalogs.append({'path':path,'blob':sha,'content':tomllib.loads(text)})
                        except tomllib.TOMLDecodeError as error:catalogs.append({'path':path,'blob':sha,'parseError':str(error)})
                    configs.append({'path':path,'blob':sha,'dependencyAndVariantLines':[{'line':i,'text':line.strip()} for i,line in enumerate(text.splitlines(),1) if re.search(r'implementation|api\(|api |compile|runtime|libs\.|projects\.|project\(|include|version|flavor|buildType|externalNative|jni|artifact|git|url|distribution',line,re.I)],
                                    'note':'Static declarations; dynamic Gradle resolution and transitive dependencies require later variant builds.'})
                elif category=='production_resource' and any('/'+s+'/' in path for s in ['navigation','menu','xml']):
                    text=blobs.text(sha)
                    navigation.append({'path':path,'blob':sha,'identifiers':sorted(set(re.findall(r'@\+?id/([\w]+)',text))),
                                       'classes':sorted(set(re.findall(r'android:name="([^"]+)"',text)))})
                elif category=='other_code_requires_review':othercode.append({'path':path,'blob':sha})
        for u in units.values():
            for key in ['modules','declaredTypes','relatedTaskIds']:u[key]=sorted(u[key])
            u['migrationStatus']='task_slice_evidence_only' if u['relatedTaskIds'] else 'no_verified_full_product_mapping'
            u['gap']='完整生产实现、实际服务接入和同版本跨功能回归尚无覆盖证明；任务关联仅为声明路径或类型线索匹配，不表示整个功能域已迁移。'
            record=allunits.setdefault(u['id'],{'id':u['id'],'versions':[],'relatedTaskIds':set(),'sourcePathExamples':[]})
            record['versions'].append({'ref':v['ref'],'commit':v['commit'],'sourceFileCount':len(u['sourceFiles'])})
            record['relatedTaskIds'].update(u['relatedTaskIds'])
            record['sourcePathExamples']=sorted(set(record['sourcePathExamples']+[x['path'] for x in u['sourceFiles']]))
        for m in modules.values():m['sourceSets']=sorted(m['sourceSets'])
        changes=None
        if prior:
            old=prior['files'];changes={'comparisonRef':prior['ref'],'relationship':'chronological_snapshot_comparison_not_proven_ancestry',
                                     'added':sorted(set(current)-set(old)),'removed':sorted(set(old)-set(current)),
                                     'modified':sorted(p for p in set(current)&set(old) if current[p]!=old[p])}
        report={'projectId':project,'ref':v['ref'],'commit':v['commit'],'tree':v['tree'],'commitDate':v['commitDate'],
                'taskConsumers':v['consumers'],'sourceProvenance':'Upstream Git tree at peeled commit; all recorded objects resolve to this commit.',
                'scopeCounts':dict(counts),'totalTrackedEntries':len(tree),'capabilityUnitCount':len(units),
                'modules':list(sorted(modules.values(),key=lambda x:x['path'])),'capabilityUnits':list(sorted(units.values(),key=lambda x:x['id'])),
                'manifests':manifests,'buildAndDependencies':configs,'versionCatalogs':catalogs,'navigationAndSystemResources':navigation,
                'submodules':[x for x in tree if x['classification']=='submodule'],'otherCodeRequiringReview':othercode,
                'productionSourceDelta':changes,'fullProductMigrationStatus':'not_established',
                'limitations':['Capability units are complete source-backed module/package groups, not an automatically proven complete behavior specification.',
                               'All source sets are inventoried; product flavors and reachability require variant-specific confirmation.',
                               'Tests, demos, debug code and uncategorized code remain visible in the full Git tree index.',
                               'Lexical type/method extraction is a search index, not an AST or invocation proof.',
                               'Generated code, Maven artifacts, native SDK and submodules need separate implementation/ABI inventories.']}
        dump(base/'inventory.json',report)
        versions.append({'ref':v['ref'],'commit':v['commit'],'commitDate':v['commitDate'],'consumers':v['consumers'],
                         'productionSourceFiles':counts['production_source'],'capabilityUnits':len(units),
                         'path':(base/'inventory.json').relative_to(OUT).as_posix()})
        prior={'ref':v['ref'],'files':current}
        print(f"{project} {v['ref']}: {counts['production_source']} production sources / {len(units)} units",flush=True)
    for u in allunits.values():u['relatedTaskIds']=sorted(u['relatedTaskIds'])
    dump(out/'capability-units.json',{'projectId':project,'unitCount':len(allunits),'units':list(sorted(allunits.values(),key=lambda x:x['id']))})
    dump(out/'versions.json',{'projectId':project,'versionCount':len(versions),'versions':versions})
    blobs.close()

if __name__=='__main__':main()
