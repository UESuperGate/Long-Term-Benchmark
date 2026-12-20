"""Read-only proof that a frozen tiny observer can target exact APK versions."""
from pathlib import Path
import argparse,hashlib,json,re,subprocess
p=argparse.ArgumentParser();p.add_argument('--observer-report',type=Path,required=True);p.add_argument('--reference-report',type=Path,action='append',required=True);p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
java=Path('D:/longterm_benchmark/.tools/temurin21/jdk-21.0.13.1+2/bin/java.exe');signer=Path('D:/longterm_benchmark/.tools/android-sdk-wikipedia/build-tools/36.0.0/lib/apksigner.jar')
def digest(path):
 with path.open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()
def certificate(path):
 r=subprocess.run([str(java),'-Xmx128m','-XX:ActiveProcessorCount=1','-jar',str(signer),'verify','--print-certs',str(path)],capture_output=True,text=True,encoding='utf8');assert r.returncode==0
 rows=re.findall(r'^Signer #\d+ certificate SHA-256 digest: ([a-f0-9]+)$',r.stdout,re.M);assert len(rows)==1;return rows[0]
report={'passed':False,'kind':'frozen-observer-exact-reference-signer-proof','devicePass':False,'sdkPass':False,'productionApksChanged':False,'references':[]}
try:
 observer=json.loads(a.observer_report.read_text());assert observer['passed'];observer_apk=a.observer_report.resolve().parent/'subject.apk';assert digest(observer_apk)==observer['artifactSha256'];cert=certificate(observer_apk);assert cert==observer['sameSignerCertificateSha256'];report['observerArtifactSha256']=observer['artifactSha256'];report['signerCertificateSha256']=cert
 for path in a.reference_report:
  reference=json.loads(path.read_text());assert reference['passed'];row=next(r for r in reference['artifacts'] if r['abis']==['x86_64']);apk=Path(row['path']);assert digest(apk)==row['sha256'];same=certificate(apk)==cert
  report['references'].append({'androidRef':reference['androidRef'],'androidCommit':reference['androidCommit'],'referenceApkSha256':row['sha256'],'sameSigner':same,'sourceBuildReportSha256':digest(path)})
  assert same,'Observer certificate differs from reference'
 report['passed']=True
finally:(out/'runner.py').write_bytes(Path(__file__).read_bytes());(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
