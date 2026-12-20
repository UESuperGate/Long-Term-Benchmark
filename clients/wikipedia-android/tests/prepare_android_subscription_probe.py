"""Prepare an isolated AndroidTest-only addition to the complete pinned product."""
import argparse
import hashlib
import json
import shutil
from pathlib import Path

ROOT=Path(__file__).resolve().parents[3]
parser=argparse.ArgumentParser();parser.add_argument('--build-report',type=Path,required=True);parser.add_argument('--output',type=Path,required=True);parser.add_argument('--evidence',type=Path,required=True);args=parser.parse_args()
receipt=json.loads(args.build_report.read_text(encoding='utf8'))
assert receipt['passed'] and receipt['androidCommit']=='12d1dd2bffea3db7ead5a69b2025bcbf287fe64d'
apk=Path(receipt['artifact']['path']);assert hashlib.sha256(apk.read_bytes()).hexdigest()==receipt['artifact']['sha256']
source=apk.parents[6];target=args.output.resolve();out=args.evidence.resolve()
assert source.is_relative_to(ROOT/'_sources') and target.is_relative_to(ROOT/'_sources')
assert not target.exists() and not out.exists()
out.mkdir(parents=True)
shutil.copytree(source,target,ignore=shutil.ignore_patterns('build','.gradle','.git','androidTest'))
test_source=Path(__file__).with_name('android_instrumentation')/'org/wikipedia/readinglist/Task04SubscriptionProbe.kt'
test_target=target/'app/src/androidTest/java/org/wikipedia/readinglist/Task04SubscriptionProbe.kt'
test_target.parent.mkdir(parents=True);shutil.copy2(test_source,test_target)
files=[]
for path in sorted((source/'app/src/main').rglob('*')):
    if not path.is_file():continue
    relative=path.relative_to(source)
    before=hashlib.sha256(path.read_bytes()).hexdigest()
    assert hashlib.sha256((target/relative).read_bytes()).hexdigest()==before
    files.append({'path':relative.as_posix(),'sha256':before})
assert len(files)>1000
(out/'production-main-source-hashes.json').write_text(json.dumps(files,indent=2),encoding='utf8')
shutil.copy2(args.build_report,out/'production-build-reference.json')
shutil.copy2(test_source,out/test_source.name)
command=[str(target/'gradlew.bat'),'--no-daemon','--no-configuration-cache','--max-workers=1',
         '-Dorg.gradle.parallel=false','-Pkotlin.compiler.execution.strategy=in-process',
         '-Dfile.encoding=UTF-8','-Dhttp.proxyHost=','-Dhttps.proxyHost=',':app:assembleProdDebugAndroidTest']
report={'kind':'complete-product-androidtest-preparation-only','prepared':True,'buildStarted':False,'nativeValidationPending':True,
        'androidCommit':receipt['androidCommit'],'productionApk':receipt['artifact'],'project':str(target),
        'mainProductionFilesVerifiedIdentical':len(files),'androidTestOnlyAddition':str(test_target.relative_to(target)),
        'testSourceSha256':hashlib.sha256(test_source.read_bytes()).hexdigest(),'command':command,
        'requiredBuildLease':'long-term-benchmark-android-full-build.lock','gradleMaxHeapMiB':4096,
        'historicalAcceptanceChanged':False,'canonicalCaseVerdict':False,'fullClientParity':False}
(out/'preparation.json').write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps({'prepared':True,'productionFilesVerified':len(files),'nativePending':True}))
