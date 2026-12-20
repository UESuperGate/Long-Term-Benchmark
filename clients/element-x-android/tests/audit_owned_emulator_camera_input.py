"""Read vendor/config bytes only; never execute the emulator or open a camera."""
from pathlib import Path
import argparse,hashlib,json,mmap,os,psutil,re
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
own=psutil.Process();allowed=own.cpu_affinity();own.cpu_affinity([2 if 2 in allowed else allowed[-1]])
if os.name=='nt':own.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS)
executable=Path('D:/Envs/Huawei/EmulatorRuntime/Emulator.exe');device=Path('D:/longterm_benchmark/harmony_devices/LTB_API23')
def sha(path):
 with path.open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()
allowed_values={'yes','no','true','false','none','emulated','virtualscene','webcam0','back','front','off','on','0','1'};files=[]
for path in [executable.parent/'emulator.json']+[device/name for name in ['config.ini','hardware-qemu.ini','huawei-settings.cfg']]:
 rows=[]
 for line in path.read_text(encoding='utf8',errors='replace').splitlines():
  if 'camera' not in line.lower() and 'virtualscene' not in line.lower():continue
  key,_,value=line.partition('=');value=value.strip();rows.append({'key':key.strip()[:100],'value':value if value.lower() in allowed_values else None,'valueSha256':hashlib.sha256(value.encode()).hexdigest()})
 files.append({'file':path.name,'sha256':sha(path),'cameraRows':rows})
with executable.open('rb') as stream,mmap.mmap(stream.fileno(),0,access=mmap.ACCESS_READ) as data:
 versions=sorted({match.group().decode() for match in re.finditer(rb'(?<![0-9])(?:6\.1\.\d{1,4}\.\d{1,4}|26\.0\.\d{1,4}\.\d{1,4})(?![0-9])',data)})
 virtualscene=data.find(b'virtualscene')>=0
report={'passed':True,'kind':'owned-emulator-camera-input-readonly-survey','sdkPass':False,'devicePass':False,'completeTaskPass':False,'emulatorExecuted':False,'deviceCommandsExecuted':False,'configurationChanged':False,'cameraOpened':False,'physicalEnvironmentCaptured':False,'isolatedCameraInputConfirmedOnInstalledRuntime':False,'installedProductVersionVerified':False,'executableSha256':sha(executable),'binaryVersionStringsOnly':versions,'virtualsceneBinaryStringPresent':virtualscene,'configurationFiles':files,'officialDocumentation':[
 {'url':'https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/ide-emulator-more-features/','access':'Official search index; direct page open requires JavaScript','virtualCameraStartsAtVersion':'26.0.0','uploadedImageDocumented':True,'imageCroppedTo720p':True,'previewDisplaysUploadedImage':True},
 {'url':'https://developer.huawei.com/consumer/cn/doc/harmonyOS-guides/ide-emulator-toolbar/','access':'Official search index; direct page open requires JavaScript','virtualCameraPanelDocumented':True}],
 'interpretation':'A binary string does not prove a supported input switch. Current installed product version and the official 26.0.0 feature applicability remain unqualified. No camera input was attempted; any future input must be a generated test QR.'}
(out/'runner.py').write_bytes(Path(__file__).read_bytes());(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({key:value for key,value in report.items() if key not in ['configurationFiles','officialDocumentation']}))
