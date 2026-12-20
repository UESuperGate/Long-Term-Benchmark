"""Read-only backend diagnosis of an ended owned notification round."""
from pathlib import Path
import argparse,hashlib,json,psycopg2,yaml
ROOT=Path(__file__).resolve().parents[3]
p=argparse.ArgumentParser();p.add_argument('--round-report',type=Path,required=True);p.add_argument('--runtime',type=Path,required=True);p.add_argument('--project',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
frozen_bridge=a.project/'entry/src/main/cpp/matrix_bridge.cpp';frozen_wrapper=a.project/'entry/src/main/ets/platform/MatrixClient.ets'
bridge=frozen_bridge.read_text(encoding='utf8');wrapper=frozen_wrapper.read_text(encoding='utf8')
branch=bridge.split('static napi_value invoke',1)[1].split('else if(w->operation=="setRoomMentionEnabled"',1)[1].split('\n',1)[0]
assert 'napi_get_value_bool(env,args[2],&w->flag)' in branch
assert "native.invoke('setInviteForMeEnabled',this.handle,enabled?1:0)" in wrapper
round_record=json.loads(a.round_report.read_text());runtime=a.runtime.resolve();assert runtime.is_relative_to(ROOT/'work')
account=json.loads((runtime/'device-account.json').read_text());assert account['owned'] and account['deactivated']
assert not round_record['passed'] and round_record['absenceVerified'] and round_record['peerAbsenceVerified'] and round_record['temporaryAccountDeactivated']
cfg=yaml.safe_load((ROOT/'_sources/integration-services/private/matrix-dendrite.yaml').read_text());db=psycopg2.connect(cfg['global']['database']['connection_string']);db.set_session(readonly=True)
try:
 cursor=db.cursor();cursor.execute('SELECT content FROM userapi_account_datas WHERE localpart=%s AND type=%s',(account['username'],'m.push_rules'));rows=cursor.fetchall();assert len(rows)==1
 rules=json.loads(rows[0][0]);invite=next(rule for rule in rules['global']['override'] if rule['rule_id']=='.m.rule.invite_for_me')
finally:db.close()
private=max(runtime.glob('product-ui-*'),key=lambda path:path.stat().st_mtime);tree=json.loads((private/'failure.json').read_text())
def walk(node):
 yield node.get('attributes',{})
 for child in node.get('children',[]):yield from walk(child)
notice=[row.get('text') for row in walk(tree) if row.get('id')=='client-notice'];assert notice==['Invite rule update failed']
report={'passed':True,'kind':'ended-owned-notification-failure-readonly-diagnosis','deviceRoundPassed':False,'sdkSetterPass':False,'completeTaskPass':False,'fullClientParity':False,'roundReportSha256':hashlib.sha256(a.round_report.read_bytes()).hexdigest(),'bothOwnedPackagesAlreadyAbsent':True,'ownedAccountAlreadyDeactivated':True,'backendQueryReadOnly':True,'actualBackendInviteEnabledAfterFailedMutation':invite['enabled'],'actualUiInviteMutationFailureNoticeObserved':True,'failedUiLayoutSha256':hashlib.sha256((private/'failure.json').read_bytes()).hexdigest(),'diagnosis':'ArkTS passes numeric 0/1; the frozen modern NAPI branch requires boolean and rejects before SDK dispatch. SDK local-rules update and backend synchronization are not proved faulty by this round.'}
report['frozenBridgeSourceSha256']=hashlib.sha256(frozen_bridge.read_bytes()).hexdigest();report['frozenWrapperSourceSha256']=hashlib.sha256(frozen_wrapper.read_bytes()).hexdigest();report['frozenArgumentTypeMismatchVerified']=True
(out/'frozen-bridge.cpp').write_bytes(frozen_bridge.read_bytes());(out/'frozen-wrapper.ets').write_bytes(frozen_wrapper.read_bytes());(out/'runner.py').write_bytes(Path(__file__).read_bytes());(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
