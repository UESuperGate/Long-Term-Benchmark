"""Build WordPress Android with private-host XML-RPC discovery after real WP.com site-info failure."""
from __future__ import annotations
import argparse,hashlib,json,os,pathlib,subprocess,sys
ROOT=pathlib.Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
p=argparse.ArgumentParser();p.add_argument('--evidence',type=pathlib.Path,required=True);a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
source=ROOT/'_sources/wordpress-baseline-236-complete'
tools=ROOT.parent/'.tools';gradle=tools/'gradle-8.2.1/bin/gradle.bat';sdk=tools/'android-sdk-wikipedia';java=tools/'temurin17/jdk-17.0.21.1+2'
login=ROOT/'_sources/WordPress-Login-Flow-Android'
patched=[
    source/'WordPress/src/main/java/org/wordpress/android/ui/accounts/LoginViewModel.kt',
    source/'WordPress/src/main/java/org/wordpress/android/ui/accounts/LoginNavigationEvents.kt',
    source/'WordPress/src/main/java/org/wordpress/android/ui/accounts/LoginActivity.java',
    source/'WordPress/src/test/java/org/wordpress/android/ui/accounts/LoginViewModelTest.kt',
    source/'local-builds.gradle',
    login/'WordPressLoginFlow/src/main/java/org/wordpress/android/login/LoginSiteAddressFragment.java',
]
report={
    'passed':False,'agentResult':False,'platform':'android','kind':'patched-selfhosted-discovery-build',
    'variant':'wordpressVanillaDebug','sourceCommit':'08547658c58afeb4f0db8da183c8ef9928ed6b41',
    'privateHostLocalXmlRpcFallback':True,
    'doesNotFakeWordPressDotComSiteInfo':True,
    'localLoginFlow':True,
    'localFluxC':False,
    'patchReason':'WP.com /connect/site-info returns real HTTP 400 for private/loopback hosts; login 1.6.0 isError path now calls handleSiteAddressError for those hosts so LoginViewModel can ShowPrivateSelfHostedLogin / XML-RPC credentials. No fabricated site-info success.',
    'patchedFiles':[{'path':str(path.relative_to(ROOT/'_sources') if path.is_relative_to(ROOT/'_sources') else path),'sha256':hashlib.sha256(path.read_bytes()).hexdigest()} for path in patched],
}
(source/'local.properties').write_text('sdk.dir='+sdk.as_posix()+'\n',encoding='utf8')
env=os.environ.copy()
for key in list(env):
    if key.lower() in ['http_proxy','https_proxy','all_proxy']:env.pop(key)
# Moderate heap: dual emulators may be up; prefer surviving over max parallelism.
env.update(JAVA_HOME=str(java),ANDROID_HOME=str(sdk),ANDROID_SDK_ROOT=str(sdk),GRADLE_USER_HOME=str(tools/'gradle-cache'))
command=[str(gradle),'--no-daemon','--max-workers=1','--no-parallel','-Dorg.gradle.jvmargs=-Xmx4096m -Dfile.encoding=UTF-8','-Pkotlin.compiler.execution.strategy=in-process','-Dhttp.proxyHost=','-Dhttps.proxyHost=',':WordPress:assembleWordpressVanillaDebug']
report['command']=command
try:
    with lock_path('long-term-benchmark-android-full-build.lock').open('a+') as lock:
        flock(lock,LOCK_EX)
        with (out/'build.log').open('w',encoding='utf8') as log:
            result=subprocess.run(command,cwd=source,env=env,stdout=log,stderr=subprocess.STDOUT)
    report['exitCode']=result.returncode
    if result.returncode!=0:raise RuntimeError('Gradle build failed; see build.log')
    artifacts=sorted((source/'WordPress/build/outputs/apk').glob('**/*.apk'))
    if not artifacts:raise RuntimeError('No APK produced')
    report['artifacts']=[{'path':str(path),'bytes':path.stat().st_size,'sha256':hashlib.sha256(path.read_bytes()).hexdigest()} for path in artifacts]
    report['passed']=True
except Exception as error:
    report['error']=str(error);raise
finally:
    (out/'build-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
    (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps({k:report[k] for k in ['passed','agentResult','artifacts','privateHostLocalXmlRpcFallback','localLoginFlow'] if k in report},indent=2))
