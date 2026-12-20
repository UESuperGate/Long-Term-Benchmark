"""Read vendor package metadata/translations only; never launch or query a camera."""
from pathlib import Path
import argparse,hashlib,json,re,shutil
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
vendor=Path('D:/Envs/Huawei/EmulatorRuntime');manifest=vendor/'sdk-pkg.json';metadata=json.loads(manifest.read_text())
assert metadata['data']['displayName']=='Emulator' and metadata['data']['path']=='emulator'
translations=[]
for name in ['emulator_cn.qm','emulator_en.qm']:
 path=vendor/'translations'/name;raw=path.read_bytes();matches=[]
 for pattern,encoding in [(rb'[\x20-\x7e]{4,}','ascii'),(rb'(?:\x00[\x20-\x7e]){4,}','utf-16-be')]:
  for match in re.finditer(pattern,raw):
   value=match.group().decode(encoding)
   if 'camera' in value.lower():matches.append({'offset':match.start(),'encoding':encoding,'text':value})
 translations.append({'file':name,'bytes':len(raw),'sha256':hashlib.sha256(raw).hexdigest(),'cameraRelatedTranslationStrings':matches})
report={'passed':True,'kind':'owned-emulator-vendor-metadata-readonly','sdkPass':False,'devicePass':False,'completeTaskPass':False,'vendorPackageVersion':metadata['data']['version'],'vendorPackageStage':metadata['data']['stage'],'packageManifestVersionVerified':True,'runningBinaryVersionVerified':False,'manifestSha256':hashlib.sha256(manifest.read_bytes()).hexdigest(),'translations':translations,'cameraImageUploadCapabilityVerified':False,'physicalCameraOpened':False,'environmentCaptured':False,'emulatorExecuted':False,'deviceCommandsExecuted':False,'configurationChanged':False,'keywordAbsenceDoesNotProveCapabilityAbsent':True}
shutil.copy2(manifest,out/'vendor-sdk-pkg.json');(out/'runner.py').write_bytes(Path(__file__).read_bytes());(out/'report.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps({key:report[key] for key in ['passed','vendorPackageVersion','manifestSha256','packageManifestVersionVerified','cameraImageUploadCapabilityVerified','emulatorExecuted','deviceCommandsExecuted','configurationChanged']}))
