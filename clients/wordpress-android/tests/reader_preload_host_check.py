"""Bounded production-preload lifecycle regression and core type checking."""
import argparse,hashlib,json,subprocess,time
from pathlib import Path
import psutil

ROOT=Path(__file__).resolve().parents[3]
parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--evidence',type=Path,required=True);args=parser.parse_args()
out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
report={'passed':False,'deviceOperationsStarted':False,'sdkStarted':False,'hostOnly':True,'resources':[]}
files=[Path(__file__),Path(__file__).with_name('reader_preload.test.cjs')]
files+=sorted((ROOT/'clients/wordpress-android/harmony/entry/src/main/ets/core').rglob('*.ts'))
files+=[ROOT/'clients/wordpress-android/harmony/entry/src/main/ets/platform'/name for name in ('ReaderPreloadHost.ets','ReaderCookiePolicy.ets','ReaderImageResponse.ets','ReaderResources.ets','ReaderCss.ets','ReaderPostPanel.ets','ReaderFeedPanel.ets','CloudAccount.ets')]
report['sourceHashes']={str(p):hashlib.sha256(p.read_bytes()).hexdigest() for p in files}
(out/'runner-source.py').write_bytes(Path(__file__).read_bytes())
def run(command,name):
    with (out/(name+'.log')).open('w',encoding='utf8') as log:
        child=subprocess.Popen(command,cwd=ROOT,stdout=log,stderr=subprocess.STDOUT);deadline=time.monotonic()+60
        while child.poll() is None:
            try:
                p=psutil.Process(child.pid);report['resources'].append({'phase':name,'rssMiB':round(p.memory_info().rss/1048576,2),'affinity':p.cpu_affinity(),'argv':p.cmdline()})
            except psutil.Error:pass
            if time.monotonic()>deadline:child.kill();child.wait();raise RuntimeError(name+' exceeded60seconds')
            time.sleep(.02)
        assert child.returncode==0,name+' failed; source/log retained'
try:
    psutil.Process().nice(psutil.BELOW_NORMAL_PRIORITY_CLASS);psutil.Process().cpu_affinity([15])
    report['availableMiBBeforeLaunch']=int(psutil.virtual_memory().available/1048576)
    if report['availableMiBBeforeLaunch']<2048:report['resourceDeferred']=True
    else:
        run(['node','--max-old-space-size=128',str(Path(__file__).with_name('reader_preload.test.cjs'))],'lifecycle')
        check=out/'typecheck.cjs'
        check.write_text("const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript'),path=require('path');const names=['ReaderPreload.ts','ReaderFeedOpen.ts','ReaderFeedModel.ts','ReaderPost.ts','ReaderFeedRepository.ts','ReaderFeed.ts','ReaderMenu.ts'];const files=names.map(n=>path.resolve('clients/wordpress-android/harmony/entry/src/main/ets/core',n));const p=ts.createProgram(files,{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.ES2020,moduleResolution:ts.ModuleResolutionKind.Node10,strict:true,noEmit:true,skipLibCheck:true});const d=ts.getPreEmitDiagnostics(p);for(const e of d)console.log((e.file?e.file.fileName+':'+e.start+': ':'')+ts.flattenDiagnosticMessageText(e.messageText,' '));console.log(JSON.stringify({coreDiagnostics:d.length,arkUiChecked:false}));if(d.length)process.exitCode=1;\n",encoding='utf8')
        run(['node','--max-old-space-size=256',str(check)],'core-typecheck')
        report['singleCpuObserved']=bool(report['resources']) and all(len(r['affinity'])==1 for r in report['resources']);assert report['singleCpuObserved']
        report['peakObservedChildMiB']=max(r['rssMiB'] for r in report['resources']);report['lifecycleTestsPassed']=5;report['coreTypeDiagnostics']=0;report['arkUiChecked']=False;report['passed']=True
except BaseException as error:report['error']=str(error)
finally:
    report['sourceInputsUnchanged']=all(hashlib.sha256(Path(p).read_bytes()).hexdigest()==value for p,value in report['sourceHashes'].items())
    if not report['sourceInputsUnchanged']:report['passed']=False
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
print(json.dumps({key:report.get(key) for key in ('passed','resourceDeferred','peakObservedChildMiB','coreTypeDiagnostics','error')}))
raise SystemExit(0 if report['passed'] else 1)
