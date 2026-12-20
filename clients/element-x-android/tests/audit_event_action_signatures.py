"""Archive current event-action source and exact checks for both pinned bindings."""
from pathlib import Path
import hashlib,json,subprocess,sys
ROOT=Path(__file__).resolve().parents[3];out=ROOT/'audits/elementx_modern_20261216/modern-upload-media-message-signature-preflight-v1';out.mkdir(parents=True,exist_ok=False)
report={'passed':False,'sdkPass':False,'devicePass':False,'completeTaskPass':False,'versions':[],'sourceSha256':{}}
try:
 for version in ['26.05.6','26.08.19']:
  result=subprocess.run([sys.executable,str(Path(__file__).with_name('modern_adapter_contract.py')),'--sdk-version',version],capture_output=True,text=True)
  (out/(version+'.json')).write_text(result.stdout,encoding='utf8');assert result.returncode==0
  record=json.loads(result.stdout);report['versions'].append({key:record[key] for key in ['sdkVersion','explicitCalls','asyncCalls','passed']})
 for name in ['matrix_bridge_modern.cpp','matrix_link_modern.inc','matrix_oauth_modern.inc','matrix_recovery_modern.inc','matrix_rooms_modern.inc','matrix_timeline_modern.inc','matrix_typing_modern.inc','matrix_event_actions_modern.inc','matrix_media_modern.inc','matrix_upload_modern.inc','matrix_members_modern.inc']:
  path=ROOT/'clients/element-x-android/native'/name;(out/name).write_bytes(path.read_bytes());report['sourceSha256'][name]=hashlib.sha256(path.read_bytes()).hexdigest()
 (out/'contract-source.py').write_bytes(Path(__file__).with_name('modern_adapter_contract.py').read_bytes());report['passed']=True
finally:(out/'runner.py').write_bytes(Path(__file__).read_bytes());(out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8');print(json.dumps(report))
