"""Pin the constructor's error family independently of grant/login errors."""
from pathlib import Path
import argparse,hashlib,json,re,subprocess,sys
ROOT=Path(__file__).resolve().parents[3]
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
rows=[]
for version in ['26.05.6','26.08.19']:
 source=ROOT/f'_sources/matrix-rust-sdk-ohos-{version}/bindings/matrix-sdk-ffi/src/qr_code.rs';text=source.read_text(encoding='utf8');(out/f'qr-code-{version}.rs').write_bytes(source.read_bytes())
 start=text.index('pub enum QrCodeDecodeError');end=text.index('pub enum HumanQrLoginError',start);declaration=text[start:end]
 assert '#[uniffi(flat_error)]' in text[max(0,start-100):start]
 variants=re.findall(r'^    ([A-Z]\w*)\s*\{',declaration,re.M);assert variants==['Crypto']
 contract=subprocess.run([sys.executable,str(Path(__file__).with_name('modern_adapter_contract.py')),'--sdk-version',version],capture_output=True,text=True,encoding='utf8');assert contract.returncode==0
 data=json.loads(contract.stdout);(out/f'abi-{version}.json').write_text(contract.stdout,encoding='utf8')
 rows.append({'sdkVersion':version,'flatErrorFamily':'QrCodeDecodeError','variant1':'Crypto','sdkQrSourceSha256':hashlib.sha256(source.read_bytes()).hexdigest(),'explicitCalls':data['explicitCalls'],'asyncCalls':data['asyncCalls']})
report={'passed':True,'kind':'pinned-sdk-qr-constructor-error-source-contract','versions':rows,'linkAdapterSha256':hashlib.sha256((ROOT/'clients/element-x-android/native/matrix_link_modern.inc').read_bytes()).hexdigest(),'runtimePass':False,'devicePass':False,'completeTaskPass':False,'agentResult':False}
(out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8');print(json.dumps(report))
