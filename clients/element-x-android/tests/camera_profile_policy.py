"""Execute actual pure profile selection; this does not open a camera."""
from pathlib import Path
import argparse,hashlib,json,shutil,subprocess
ROOT=Path(__file__).resolve().parents[3]
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
source=ROOT/'clients/element-x-android/qr-platform/DeviceQrCamera.ets';text=source.read_text(encoding='utf8');shutil.copy2(source,out/source.name)
methods=text[text.index('  private profile('):text.index('  private async dispose(')]
for value in [':camera.Profile[]',':camera.CameraFormat',':camera.Profile']:methods=methods.replace(value,'')
methods=methods.replace('private ','')
program="const camera={CameraFormat:{CAMERA_FORMAT_RGBA_8888:3,CAMERA_FORMAT_YUV_420_SP:1003}};\nclass Selector {\n"+methods+'}\n'
program+='''
const selector=new Selector();
const p=(format,width,height)=>({format,size:{width,height}});
const rgba=p(3,1280,720),yuv=p(1003,1280,720),large=p(1003,3840,2160),jpeg=p(2000,1280,720);
const checks=[];
function check(name,passed){checks.push({name,passed});if(!passed)throw new Error(name);}
check('advertised-rgba-720p-selected',selector.previewProfile([large,yuv,rgba])===rgba);
check('real-yuv-only-device-retained',selector.previewProfile([large,yuv])===yuv);
const fallback=p(3,640,480);check('rgba-only-smaller-profile-retained',selector.previewProfile([fallback])===fallback);
check('photo-720p-preferred-only-when-advertised',selector.profile([p(2000,4000,3000),jpeg],2000)===jpeg);
let rejected=false;try{selector.previewProfile([p(2000,1280,720)]);}catch(_){rejected=true;}check('unsupported-preview-format-fails',rejected);
rejected=false;try{selector.previewProfile([p(3,5000,5000)]);}catch(_){rejected=true;}check('oversize-input-fails',rejected);
console.log(JSON.stringify(checks));
'''
path=out/'profile-test.js';path.write_text(program,encoding='utf8');node=shutil.which('node');assert node
result=subprocess.run([node,'--max-old-space-size=32',str(path)],capture_output=True,text=True,encoding='utf8');assert result.returncode==0,result.stderr
checks=json.loads(result.stdout);report={'passed':all(row['passed'] for row in checks),'kind':'actual-camera-profile-selection-host','sourceSha256':hashlib.sha256(source.read_bytes()).hexdigest(),'checks':checks,'devicePass':False,'cameraCaptureClaim':False,'cameraPermissionChanged':False,'completeTaskPass':False,'agentResult':False}
(out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8');print(json.dumps(report))
