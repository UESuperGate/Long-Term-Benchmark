"""Build the complete pinned WordPress application, preserving upstream sources."""
from pathlib import Path
from contextlib import contextmanager
import argparse,hashlib,json,os,shutil,subprocess,urllib.request,zipfile
from ltb_filelock import lock_path,flock,LOCK_EX
ROOT=Path(__file__).resolve().parents[1]
BASELINES = {
    '23.6': ('wordpress-baseline-236-complete', '08547658c58afeb4f0db8da183c8ef9928ed6b41'),
    '23.7': ('wordpress-baseline-237', '3dbc6929c7a74a12af63a616a22b0674010d122d'),
}
VARIANTS = {
    'wordpressVanillaDebug': ('wordpressVanilla', 'org.wordpress.android'),
    'jetpackWasabiDebug': ('jetpackWasabi', 'com.jetpack.android.beta'),
}
p = argparse.ArgumentParser()
p.add_argument('--ref', choices=BASELINES, default='23.6', help='Fixed Android release to build')
p.add_argument('--variant', choices=VARIANTS, default='wordpressVanillaDebug')
p.add_argument('--checkout', type=Path, help='Use a separate clean checkout of the selected fixed release')
p.add_argument('--controlled-cloud', action='store_true', help='Install the loopback account adapter in a disposable fixed WordPress or Jetpack debug checkout')
p.add_argument('--controlled-checkout', action='store_true', help='Use the loopback WebView checkout fixture for 23.7')
p.add_argument('--controlled-explicit-cancel', action='store_true', help='Exercise the existing checkout close-button input in the isolated 23.7 fixture')
p.add_argument('--evidence', type=Path, required=True)
p.add_argument('--prepare-only', action='store_true')
p.add_argument('--heap-mb', type=int, default=4096)
a = p.parse_args()
assert a.heap_mb >= 1536
out = a.evidence.resolve()
out.mkdir(parents=True, exist_ok=False)
checkout_name, expected = BASELINES[a.ref]
source = a.checkout.resolve() if a.checkout else ROOT / '_sources' / checkout_name
adapter_relative = Path('WordPress/src') / a.variant / 'java/org/wordpress/android/modules/ControlledCloudModule.java'
adapter_destination = source / adapter_relative
if a.controlled_cloud and (not a.checkout or not source.is_relative_to(ROOT / '_sources') or
                           not source.name.startswith('wordpress-cloud-fixture-') or a.variant not in ('wordpressVanillaDebug', 'jetpackWasabiDebug')):
 p.error('Controlled cloud requires a separate wordpress-cloud-fixture-* checkout under _sources and one of the two fixed debug variants')
if not a.controlled_cloud and adapter_destination.exists():
 p.error('The checkout contains the controlled cloud adapter')
if a.controlled_checkout and (not a.controlled_cloud or a.ref != '23.7'):
 p.error('Controlled checkout requires the 23.7 controlled cloud build')
if a.controlled_explicit_cancel and not a.controlled_checkout:
 p.error('Explicit cancellation requires the isolated controlled checkout build')
assert subprocess.check_output(['git','-C',str(source),'rev-parse','HEAD'],text=True).strip()==expected
assert not subprocess.check_output(['git','-C',str(source),'diff','--name-only','HEAD'],text=True).strip()
tools=ROOT.parent/'.tools';gradle=tools/'gradle-8.2.1/bin/gradle.bat';sdk=next((Path(p) for p in [os.environ.get('ANDROID_HOME'),os.environ.get('ANDROID_SDK_ROOT'),'D:/Envs/Android/Sdk',str(tools/'android-sdk-wikipedia')] if p and (Path(p)/'platforms/android-34/android.jar').exists() and (Path(p)/'build-tools/33.0.1/aapt2.exe').exists()), tools/'android-sdk-wikipedia');java=tools/'temurin17/jdk-17.0.21.1+2'
assert (sdk/'platforms/android-34/android.jar').exists() and (sdk/'build-tools/33.0.1/aapt2.exe').exists() and (java/'bin/java.exe').exists()
flavor, application_id = VARIANTS[a.variant]
apk_dir=source/'WordPress/build/outputs/apk'/flavor/'debug'
report={'passed':False,'agentResult':False,'fullClientParity':False,'sourceCommit':expected,'sourceTag':a.ref,'variant':a.variant,'applicationId':application_id,'gradleVersion':'8.2.1','compileSdk':34,'targetSdk':33,'minimumSdk':24,'credentials':'Upstream example placeholders only; WordPress.com authenticated integration is not verified.'}

def variant_artifacts(directory,variant,bundle):
 metadata=json.loads((directory/'output-metadata.json').read_text(encoding='utf8'))
 assert metadata['variantName']==variant and metadata['applicationId']==bundle
 apks=[]
 for entry in metadata['elements']:
  path=directory/entry['outputFile']
  assert path.resolve().parent==directory.resolve() and path.suffix=='.apk' and path.is_file()
  apks.append(path)
 assert apks and len(set(apks))==len(apks)
 return apks


@contextmanager
def preserve_variant_outputs(directory,variant,bundle,backup_root):
 metadata=directory/'output-metadata.json'
 if not metadata.is_file():
  yield
  return
 existing=[*variant_artifacts(directory,variant,bundle),metadata]
 backup=backup_root/'prior-variant'
 backup.mkdir()
 for path in existing:
  shutil.copyfile(path,backup/path.name)
 try:
  yield
 finally:
  for path in existing:
   (backup/path.name).replace(path)
  backup.rmdir()


@contextmanager
def checkout_overlay():
 if not a.controlled_checkout:
  yield
  return
 base=Path('WordPress/src/main/java/org/wordpress/android/ui')
 replacements={
  base/'WPWebViewActivity.java': (
   '        mWebView.postUrl(authenticationURL, postData.getBytes());',
   '        if (this instanceof org.wordpress.android.ui.domains.DomainRegistrationCheckoutWebViewActivity) {\n'
   '            authenticationURL = "http://127.0.0.1:18779/wp-login.php";\n'
   '        }\n'
   '        mWebView.postUrl(authenticationURL, postData.getBytes());',
  ),
  base/'domains/DomainRegistrationCheckoutWebViewClient.kt': (
   '    override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest) = !canNavigateTo(request.url)',
   '    override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {\n'
   '        val url = request.url\n'
   '        return !(request.isForMainFrame && url.scheme == "http" && url.host == "127.0.0.1" &&\n'
   '            url.port == 18779 && url.path == CHECKOUT_SUCCESS_PATH_PREFIX)\n'
   '    }',
  ),
 }
 originals={}
 report['controlledCheckout']={'loopbackPort':18779,'overlays':[]}
 if a.controlled_explicit_cancel:
  # Input adapter only. Keep cancelCheckout, parseResult and the purchase
  # result receiver byte-for-byte unchanged. Default purchase input is false;
  # ordinary Back is tested independently with the unmodified input.
  replacements[base/'domains/DomainRegistrationCheckoutWebViewActivity.kt']=(
   'putExtra(SHOW_CLOSE_BUTTON, input.showCloseButton)',
   'putExtra(SHOW_CLOSE_BUTTON, true /* controlled contract input */)',
  )
  report['controlledCheckout']['explicitCloseButtonInput']=True
  report['controlledCheckout']['inputBoundary']='SHOW_CLOSE_BUTTON=true; original cancellation/parser/receiver unchanged; separate from normal purchase Back'
 try:
  for relative,(old,new) in replacements.items():
   path=source/relative
   original=path.read_bytes()
   original_digest=hashlib.sha256(original).hexdigest()
   frozen=subprocess.check_output(['git','-C',str(source),'show',f'HEAD:{relative.as_posix()}'])
   assert original.replace(b'\r\n',b'\n') == frozen.replace(b'\r\n',b'\n'), relative
   assert original.count(old.encode()) == 1, relative
   replacement=new.replace('\n','\r\n') if b'\r\n' in original else new
   modified=original.replace(old.encode(),replacement.encode())
   originals[path]=original
   path.write_bytes(modified)
   (out/path.name).write_bytes(modified)
   report['controlledCheckout']['overlays'].append({'path':relative.as_posix(),
    'originalSha256':original_digest,'overlaySha256':hashlib.sha256(modified).hexdigest()})
  yield
 finally:
  for path,original in originals.items():
   path.write_bytes(original)
  report['controlledCheckout']['restored']=all(path.read_bytes()==original for path,original in originals.items())

try:
 if a.controlled_cloud:
  adapter_source=ROOT/'clients/wordpress-android/tests/ControlledCloudModule.java'
  content=adapter_source.read_bytes()
  adapter_destination.parent.mkdir(parents=True,exist_ok=True)
  if adapter_destination.exists():
   assert adapter_destination.read_bytes()==content, 'Existing cloud overlay differs from the test adapter'
  else:
   with adapter_destination.open('xb') as target:
    target.write(content)
  (out/adapter_source.name).write_bytes(content)
  report['controlledCloud']={'loopbackPort':18779,'sourceOverlay':adapter_relative.as_posix(),
                            'sourceOverlaySha256':hashlib.sha256(content).hexdigest()}
  report['credentials']='Disposable local fixture only.'
 if not gradle.exists():
  url='https://services.gradle.org/distributions/gradle-8.2.1-bin.zip';opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
  checksum=opener.open(url+'.sha256',timeout=60).read().decode().strip();assert len(checksum)==64
  archive=out/'gradle-8.2.1-bin.zip';digest=hashlib.sha256()
  with opener.open(url,timeout=120) as response,archive.open('wb') as destination:
   while block:=response.read(1024*1024):destination.write(block);digest.update(block)
  assert digest.hexdigest()==checksum
  with zipfile.ZipFile(archive) as bundle:
   assert all((tools/name).resolve().is_relative_to(tools.resolve()) for name in bundle.namelist())
   bundle.extractall(tools)
  report['gradleDownload']={'url':url,'sha256':checksum}
 properties=source/'gradle.properties'
 if not properties.exists():shutil.copyfile(source/'gradle.properties-example',properties)
 (source/'local.properties').write_text('sdk.dir='+sdk.as_posix()+'\n',encoding='utf8')
 report['prepared']=True
 if not a.prepare_only:
  env=os.environ.copy()
  for key in list(env):
   if key.lower() in ['http_proxy','https_proxy','all_proxy']:env.pop(key)
  env.update(JAVA_HOME=str(java),ANDROID_HOME=str(sdk),ANDROID_SDK_ROOT=str(sdk),GRADLE_USER_HOME=str(tools/'gradle-cache'))
  task=':WordPress:assemble'+a.variant[0].upper()+a.variant[1:]
  command=[str(gradle),'--no-daemon','--max-workers=1','--no-parallel','-Dorg.gradle.jvmargs=-Xmx'+str(a.heap_mb)+'m -Dfile.encoding=UTF-8','-Pkotlin.compiler.execution.strategy=in-process','-Dhttp.proxyHost=','-Dhttps.proxyHost=',task]
  report['command']=command
  def build_variant():
   with checkout_overlay(), (out/'build.log').open('w',encoding='utf8') as log:
    result=subprocess.run(command,cwd=source,env=env,stdout=log,stderr=subprocess.STDOUT)
   report['exitCode']=result.returncode
   assert result.returncode==0,'See build.log'
   return variant_artifacts(apk_dir,a.variant,application_id)

  with lock_path('long-term-benchmark-android-full-build.lock').open('a+') as lock:
   flock(lock,LOCK_EX)
   if a.controlled_checkout:
    archive=out/'artifacts'
    archive.mkdir()
    with preserve_variant_outputs(apk_dir,a.variant,application_id,out):
     apks=[Path(shutil.copyfile(path,archive/path.name)) for path in build_variant()]
   else:
    apks=build_variant()
   report['artifacts']=[{'path':str(path),'bytes':path.stat().st_size,
                         'sha256':hashlib.sha256(path.read_bytes()).hexdigest()} for path in apks]
  report['passed']=True
except Exception as error:report['error']=str(error);raise
finally:
 shutil.copyfile(__file__,out/'build-source.py');(out/'report.json').write_text(json.dumps(report,indent=2))
print(json.dumps(report))
