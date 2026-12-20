"""Audit the optional canonical French alias against all three exact source pins."""
import argparse
import ast
import hashlib
import json
import subprocess
from pathlib import Path
from types import SimpleNamespace

ROOT=Path(__file__).resolve().parents[3]
parser=argparse.ArgumentParser();parser.add_argument('--evidence',type=Path,required=True);args=parser.parse_args()
out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
builder=Path(__file__).with_name('build_android_local_integration.py')
tree=ast.parse(builder.read_text(encoding='utf8'))
# Execute only the builder's audited literal replacement calls, never archive,
# build, install, network, arbitrary top-level statements, or credential reads.
nodes=[]
for node in tree.body:
    if isinstance(node,ast.Assign) and any(isinstance(target,ast.Name) and target.id=='sdk_dir' for target in node.targets):break
    if isinstance(node,ast.Expr) and isinstance(node.value,ast.Call) and isinstance(node.value.func,ast.Name) and node.value.func.id=='replace':nodes.append(node)
    if isinstance(node,ast.If) and isinstance(node.test,ast.Attribute) and node.test.attr=='include_french_loopback':nodes.append(node)
assert len(nodes)>8
roles={'first_version':'6a085362ecf74ff69a3abf689038ba2882976c07','base':'8b7427f178b619aeb585fbcbb8a02e5ea0f0b68c','final':'12d1dd2bffea3db7ead5a69b2025bcbf287fe64d'}
results=[]
for role,commit in roles.items():
    files,changes={},[]
    def original(relative):
        return subprocess.check_output(['git','-C',str(ROOT/'_sources/wikipedia-baseline-50566'),'show',commit+':'+relative])
    def replace(relative,old,new):
        text=files.get(relative)
        if text is None:text=original(relative).decode('utf8')
        assert text.count(old)==1,(role,relative,text.count(old))
        files[relative]=text.replace(old,new)
        changes.append({'file':relative,'old':old,'new':new})
    execute=ast.fix_missing_locations(ast.Module(body=nodes,type_ignores=[]))
    exec(compile(execute,str(builder),'exec'),{'replace':replace,'a':SimpleNamespace(bundle='org.wikipedia.integration',include_french_loopback=True)})
    relative='app/src/main/java/org/wikipedia/dataclient/WikiSite.kt'
    site=files[relative]
    for fragment in ['WikiSite("http://localhost:81", "fr")','url == "localhost:81" -> Uri.parse("http://localhost:81")','if (authority == "localhost:81") languageCode = "fr"']:
        assert fragment in site
    folder=out/role;folder.mkdir()
    (folder/'WikiSite-original.kt').write_bytes(original(relative))
    (folder/'WikiSite-bound.kt').write_text(site,encoding='utf8')
    protected=['app/src/main/java/org/wikipedia/database/WikiSiteTypeConverter.kt','app/src/main/java/org/wikipedia/dataclient/SharedPreferenceCookieManager.kt']
    assert not any(path in files for path in protected)
    results.append({'role':role,'commit':commit,'replacementCount':len(changes),'unchangedProductionFiles':[{'path':path,'sha256':hashlib.sha256(original(path)).hexdigest()} for path in protected]})
report={'kind':'source-binding-audit-only','passed':True,'roles':results,'builderSha256':hashlib.sha256(builder.read_bytes()).hexdigest(),
        'declaredOrigins':{'en':'http://localhost','fr':'http://localhost:81'},'anonymousFixtureOnlyLanguages':['fr'],
        'deviceReverseRequired':{'80':18765,'81':18765},'nativeFrenchRoomIdentityPending':True,
        'productionRoomConverterCookieJarAndEqualityChanged':False,'historicalAcceptanceChanged':False,'fullClientParity':False}
(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps({'passed':True,'sourcePins':len(results),'nativeFrenchPending':True}))
