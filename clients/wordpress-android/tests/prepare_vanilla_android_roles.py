"""Prepare both exact WordPress Vanilla Android roles; never build or use a device."""
import argparse,datetime,hashlib,json,os,subprocess,sys
from pathlib import Path
import psutil
ROOT=Path(__file__).resolve().parents[3]
ROLES=[('23.6','08547658c58afeb4f0db8da183c8ef9928ed6b41','wordpress-baseline-236-complete','wordpress-cloud-fixture-236-vanilla-20261217-v1','1382'),
       ('23.7','3dbc6929c7a74a12af63a616a22b0674010d122d','wordpress-baseline-237','wordpress-cloud-fixture-237-vanilla-20261217-v1','1385')]
parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--evidence',required=True,type=Path);args=parser.parse_args()
out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
report={'prepared':False,'built':False,'gradleStarted':False,'sdkStarted':False,'deviceOperationsStarted':False,'formalVanillaUiPassed':False,'roles':[]}
script=Path(__file__).read_bytes();(out/'runner-source.py').write_bytes(script)
env=os.environ.copy();env['GIT_LFS_SKIP_SMUDGE']='1';env['GIT_OPTIONAL_LOCKS']='0'
psutil.Process().nice(psutil.BELOW_NORMAL_PRIORITY_CLASS);psutil.Process().cpu_affinity([15])
def git(path,*command):
    result=subprocess.run(['git','-c','core.longpaths=true','-C',str(path),*command],capture_output=True,cwd=ROOT,env=env)
    assert result.returncode==0,'Git '+command[0]+' failed: '+result.stderr.decode('utf8',errors='replace')
    return result.stdout
def business_manifest(path):
    files=git(path,'ls-files','-z').split(b'\0');rows=[]
    for raw in files:
        if not raw:continue
        relative=raw.decode('utf8');file=path/relative
        if file.suffix.lower() in ('.java','.kt','.xml','.gradle','.kts','.json','.properties','.toml','.yaml','.yml'):
            rows.append({'path':relative,'sha256':hashlib.sha256(file.read_bytes()).hexdigest()})
    return rows
try:
    # Existing cached tooling only: preparation must not turn into a download.
    assert (ROOT.parent/'.tools/gradle-8.2.1/bin/gradle.bat').exists()
    builder=ROOT/'scripts/build_wordpress_android.py';builder_bytes=builder.read_bytes();report['builderSha256']=hashlib.sha256(builder_bytes).hexdigest()
    for version,commit,baseline_name,checkout_name,version_code in ROLES:
        source=ROOT/'_sources'/baseline_name;target=ROOT/'_sources'/checkout_name;role={'version':version,'expectedCommit':commit,'variant':'wordpressVanillaDebug','applicationId':'org.wordpress.android','checkout':str(target),'createdByRun':False}
        report['roles'].append(role)
        assert target.parent==ROOT/'_sources' and target.name.startswith('wordpress-cloud-fixture-')
        assert git(source,'rev-parse','HEAD').decode().strip()==commit
        if not target.exists():
            command=['git','-c','core.longpaths=true','clone','--shared','--no-checkout',str(source),str(target)]
            result=subprocess.run(command,capture_output=True,cwd=ROOT,env=env);(out/(version+'-clone.log')).write_bytes(result.stdout+result.stderr)
            assert result.returncode==0,'Isolated checkout clone failed; partial directory preserved'
            role['createdByRun']=True;git(target,'checkout','--detach',commit)
        assert git(target,'rev-parse','HEAD').decode().strip()==commit
        assert not git(target,'diff','--name-only','HEAD').strip(),'Preserve unexpected tracked changes'
        flags=git(target,'ls-files','-v','-z').split(b'\0')
        assert not any(item and (chr(item[0]).islower() or item[:1]==b'S') for item in flags),'Hidden assumed/skip-worktree tracked changes are not accepted'
        role['treeBefore']=git(target,'rev-parse','HEAD^{tree}').decode().strip()
        before=business_manifest(target);(out/(version+'-business-before.json')).write_text(json.dumps(before,indent=2)+'\n',encoding='utf8')
        properties={}
        for line in (target/'version.properties').read_text(encoding='utf8').splitlines():
            key,sep,value=line.partition('=')
            if sep:properties[key.strip()]=value.strip()
        assert properties['versionName']==version and properties['versionCode']==version_code
        role['versionName']=properties['versionName'];role['versionCode']=properties['versionCode']
        command=[sys.executable,str(builder),'--ref',version,'--variant','wordpressVanillaDebug','--checkout',str(target),'--controlled-cloud','--heap-mb','4096','--prepare-only','--evidence',str(out/(version+'-prepare'))]
        result=subprocess.run(command,capture_output=True,cwd=ROOT,env=env);(out/(version+'-prepare.log')).write_bytes(result.stdout+result.stderr)
        assert result.returncode==0,'Vanilla prepare failed; no build was requested'
        prepared=json.loads((out/(version+'-prepare/report.json')).read_text(encoding='utf8'))
        assert prepared['prepared'] and not prepared['passed'] and 'command' not in prepared and 'artifacts' not in prepared
        assert prepared['variant']=='wordpressVanillaDebug' and prepared['applicationId']=='org.wordpress.android' and prepared['sourceCommit']==commit
        assert 'controlledCheckout' not in prepared
        overlay=target/prepared['controlledCloud']['sourceOverlay'];adapter=ROOT/'clients/wordpress-android/tests/ControlledCloudModule.java'
        assert overlay.read_bytes()==adapter.read_bytes()
        assert not (target/'WordPress/src/jetpackWasabiDebug/java/org/wordpress/android/modules/ControlledCloudModule.java').exists()
        after=business_manifest(target);assert after==before and not git(target,'diff','--name-only','HEAD').strip()
        role.update(prepared=True,businessSourceByteUnchanged=True,businessFiles=len(before),treeAfter=git(target,'rev-parse','HEAD^{tree}').decode().strip(),sourceOverlay=prepared['controlledCloud'],compileSdk=34,targetSdk=33,minSdk=24)
        assert role['treeBefore']==role['treeAfter']
        role['externalConfigHashes']={name:hashlib.sha256((target/name).read_bytes()).hexdigest() for name in ('gradle.properties','local.properties')}
        role['externalConfigBoundary']='Original upstream example placeholder configuration and explicit loopback interceptor only. Values are not printed. No business-source/feature-toggle/checkout/cancel/parser/receiver overlay.'
        role['futureBuildCommand']=['python','scripts/build_wordpress_android.py','--ref',version,'--variant','wordpressVanillaDebug','--checkout',str(target.relative_to(ROOT)),'--controlled-cloud','--heap-mb','4096','--evidence','audits/wordpress_parallel_20261216/vanilla-'+version.replace('.','')+'-full-build-v1']
    assert builder.read_bytes()==builder_bytes and Path(__file__).read_bytes()==script
    report['prepared']=True;report['businessSourceUnchanged']=True
except BaseException as error:report['error']=repr(error)
finally:
    report['endedAt']=datetime.datetime.now().isoformat();(out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
print(json.dumps({'prepared':report['prepared'],'roles':[{'version':r['version'],'prepared':r.get('prepared'),'businessFiles':r.get('businessFiles')} for r in report['roles']],'gradleStarted':False,'deviceOperationsStarted':False,'error':report.get('error')}))
sys.exit(0 if report['prepared'] else 1)
