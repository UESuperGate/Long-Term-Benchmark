"""Prepare source only: same explicit controlled WikiSite identities on both OSes."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys

ROOT=Path(__file__).resolve().parents[3]
p=argparse.ArgumentParser();p.add_argument('--output',type=Path,required=True);p.add_argument('--bundle',required=True);p.add_argument('--port',type=int,default=52216);args=p.parse_args()
assert args.port==52216,'Preserving the frozen device gateway binding'
projects={'en':'http://localhost','fr':'http://localhost:81'}
references=[]
for role,path in [
    ('base','android-task04-french-pair-build-20261217-v2/base/report.json'),
    ('final','android-task04-french-final-build-20261217-v5/final/report.json')]:
    report_path=ROOT/'audits/wikipedia_full_migration_20261210'/path
    receipt=json.loads(report_path.read_text(encoding='utf8'));assert receipt['passed']
    project=Path(receipt['project'])
    wiki=project/'app/src/main/java/org/wikipedia/dataclient/WikiSite.kt'
    adapter=project/'app/src/main/java/org/wikipedia/readinglist/sync/ReadingListSyncAdapter.kt'
    source=wiki.read_text(encoding='utf8');producer=adapter.read_text(encoding='utf8')
    assert 'if (languageCode == "fr") return WikiSite("http://localhost:81", "fr")' in source
    assert 'if (languageCode == "en") return WikiSite("http://localhost", "en")' in source
    assert '"${title.wikiSite.scheme()}://${title.wikiSite.authority()}"' in producer
    with Path(receipt['artifact']['path']).open('rb') as stream:assert hashlib.file_digest(stream,'sha256').hexdigest()==receipt['artifact']['sha256']
    references.append({'role':role,'report':str(report_path.relative_to(ROOT)),'artifactSha256':receipt['artifact']['sha256'],
        'wikiSiteSourceSha256':hashlib.sha256(wiki.read_bytes()).hexdigest(),'remoteProducerSourceSha256':hashlib.sha256(adapter.read_bytes()).hexdigest()})

origin='http://127.0.0.1:'+str(args.port)
subprocess.run([sys.executable,str(Path(__file__).with_name('prepare_local_integration.py')),'--output',str(args.output),
    '--bundle',args.bundle,'--local-origin',origin,'--readinglists-mock',origin,'--profile','task04_final'],check=True,cwd=ROOT)
project=args.output.resolve();target=project/'entry/src/main/ets/core/ReadingListProjectOriginConfig.ts';raw=target.read_bytes()
before='export const READING_LIST_PROJECT_ORIGIN_OVERRIDES: Record<string,string> = {};'
after='export const READING_LIST_PROJECT_ORIGIN_OVERRIDES: Record<string,string> = '+json.dumps(projects)+';'
text=raw.decode('utf8');assert text.count(before)==1;target.write_text(text.replace(before,after),encoding='utf8')
binding_path=project/'integration-source-binding.json';binding=json.loads(binding_path.read_text(encoding='utf8'))
binding.update({'networkMockOnly':True,'controlledWikiSitesOnly':True,'projectOrigins':projects,'androidSourceBindings':references,
    'productionDefaultProjectOriginsUnchanged':True,'serverPlatformRoutingChanged':False,'serverProjectDataRewritten':False,
    'applicationInstalled':False,'built':False,'canonicalCaseVerdict':False})
binding['changes'].append({'file':target.relative_to(project).as_posix(),'kind':'explicit-controlled-WikiSite-project-identities',
    'before':hashlib.sha256(raw).hexdigest(),'after':hashlib.sha256(target.read_bytes()).hexdigest(),'old':before,'new':after})
binding_path.write_text(json.dumps(binding,indent=2),encoding='utf8')
print(json.dumps({'project':str(project),'sourceOnly':True,'projectOrigins':projects,'androidBindings':len(references)}))
