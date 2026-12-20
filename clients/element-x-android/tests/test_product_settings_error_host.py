"""Replay the archived actual settings failure through the real wait function."""
from pathlib import Path
import argparse,ast,hashlib,json,time
ROOT=Path(__file__).resolve().parents[3]
p=argparse.ArgumentParser();p.add_argument('--runtime',type=Path,required=True);p.add_argument('--failed-round',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
source=Path(__file__).with_name('modern_product_link_device.py');tree=ast.parse(source.read_text(encoding='utf8'));functions=[node for node in tree.body if isinstance(node,ast.FunctionDef) and node.name in ['walk','text','visible','assert_no_product_error','reveal','wait']];assert len(functions)==6
runtime=a.runtime.resolve();assert runtime.is_relative_to(ROOT/'work');failed=json.loads(a.failed_round.read_text());assert not failed['passed'] and failed['absenceVerified'] and failed['peerAbsenceVerified'];expected=[row['layoutSha256'] for row in failed['observations'] if row['stage']=='failure'];assert len(expected)==1
layouts=[path for path in runtime.glob('product-ui-*/failure.json') if hashlib.sha256(path.read_bytes()).hexdigest()==expected[0]];assert layouts;layout=layouts[0];real=json.loads(layout.read_text())
context={'time':time,'ORDER':[],'swipe':lambda *args:False};exec(compile(ast.Module(body=functions,type_ignores=[]),str(source),'exec'),context)
assert context['text'](real,'client-notice')=='Invite rule update failed'
report={'passed':False,'kind':'real-archived-settings-failure-driver-replay','sdkPass':False,'devicePass':False,'completeTaskPass':False,'realFailureLayoutSha256':hashlib.sha256(layout.read_bytes()).hexdigest(),'productionDriverSourceSha256':hashlib.sha256(source.read_bytes()).hexdigest(),'realDeviceInputPerformed':False}
def rejected(layout,expected):
 context['dump']=lambda name:layout
 try:context['wait']('settings-notif-invite',timeout=.1)
 except AssertionError as error:assert str(error)==expected;return
 raise AssertionError('Actual wait function accepted the failed settings milestone')
def node(control,value):return {'attributes':{'id':control,'text':value,'visible':'true'},'children':[]}
def synthetic(control,value):return {'attributes':{},'children':[node('settings-notif-invite','Invites for me: on'),node(control,value)]}
try:
 rejected(real,'Actual product notification mutation failed; details private')
 for notice in ['Room mentions update failed','Invite rule update failed','Encrypted default update failed']:rejected(synthetic('client-notice',notice),'Actual product notification mutation failed; details private')
 rejected(synthetic('settings-operation-error','Synthetic SDK error'),'Actual product settings operation failed; details private')
 rejected(synthetic('members-operation-error','Synthetic SDK error'),'Actual product member operation failed; details private')
 context['dump']=lambda name:node('settings-notif-invite','Invites for me: on');assert context['wait']('settings-notif-invite',timeout=.1)['attributes']['id']=='settings-notif-invite'
 report.update(passed=True,archivedRealFailureRejectedBeforeMilestone=True,failedRoundReportSha256=hashlib.sha256(a.failed_round.read_bytes()).hexdigest(),syntheticFailureCases=5,successfulMilestoneAccepted=True,timeoutExtended=False)
finally:(out/'runner.py').write_bytes(Path(__file__).read_bytes());(out/'production-driver.py').write_bytes(source.read_bytes());(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
