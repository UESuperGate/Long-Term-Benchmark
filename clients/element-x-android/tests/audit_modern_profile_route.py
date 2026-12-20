"""Pre-build source coverage for the exact planned product settings/link route.

This is intentionally narrower than all-client parity and never substitutes for
SDK/device execution. Known nonfatal unsupported UI paths remain explicit.
"""
from pathlib import Path
import argparse,hashlib,json,re,shutil
ROOT=Path(__file__).resolve().parents[3]
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);p.add_argument('--project',type=Path);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
paths={
 'page':'clients/element-x-android/harmony/entry/src/main/ets/pages/Index.ets',
 'wrapper':'clients/element-x-android/harmony/entry/src/main/ets/platform/MatrixClient.ets',
 'bridge':'clients/element-x-android/native/matrix_bridge_modern.cpp',
 'rooms':'clients/element-x-android/native/matrix_rooms_modern.inc',
 'members':'clients/element-x-android/native/matrix_members_modern.inc',
 'eventActions':'clients/element-x-android/native/matrix_event_actions_modern.inc',
 'media':'clients/element-x-android/native/matrix_media_modern.inc',
 'upload':'clients/element-x-android/native/matrix_upload_modern.inc',
 'memberProjection':'clients/element-x-android/native/modern_member_render.hpp',
 'generator':'clients/element-x-android/prepare_harmony.py',
 'flags':'clients/element-x-android/harmony/entry/src/main/ets/core/ElementCoreAndConfig.ts',
}
source={name:(ROOT/path).read_text(encoding='utf8') for name,path in paths.items()}
execute=source['bridge'].split('static void execute',1)[1].split('static void complete',1)[0]
implemented=set(re.findall(r'w.operation=="([A-Za-z0-9]+)"',execute))
routes={
 'oauthAndColdRestore':['create','restore','loginMethods','startOidcLogin','finishOidcLogin','cancelOidcLogin','exportSession','userId','deviceId'],
 'chatsAndSecurity':['startSync','rooms','encryptionStatus','enableRecovery','sdkRecoveryStatus'],
 'settingsAndIdentity':['canDeactivateAccount','slidingSyncPreference','userId','deviceId','displayName','notificationRules','setDisplayName'],
 'notificationMutations':['setRoomMentionEnabled','setInviteForMeEnabled','setDefaultEncryptedNotificationMode'],
 'linking':['sessionAuthKind','canLinkNewDevice','startLinkMobile','linkDeviceState','cancelLinkDevice','sendLinkCheckCode','confirmLinkAuthorization','scanLinkDesktop'],
 'conversation':['createRoom','rooms','openTimeline','timeline','sendMessage','roomReadState','callStatus','fetchText','closeTimeline'],
 'conversationPresenceAndReadState':['typingUsers','typingNotice','setRoomUnread','markRoomRead','timelineReadReceipt','retryMessages'],
 'remoteMessageActions':['replyMessage','editMessage','redactMessage','reactMessage','sendHtml'],
 'mediaDownloads':['getMediaContent','getMediaFile'],
 'mediaUploads':['sendFile','sendImage'],
 'peopleRead':['members'],
 'peopleModeration':['kickMember','banMember','unbanMember'],
 'signOut':['logout','stopSync','close'],
}
missing={route:sorted(set(operations)-implemented) for route,operations in routes.items()}
assert not any(missing.values()),missing
boolean_branches=[line for line in source['bridge'].splitlines() if 'napi_get_boolean(env,w->flag,&value)' in line]
assert any('w->operation=="canDeactivateAccount"' in line for line in boolean_branches)
assert all(any('w->operation=="'+operation+'"' in line for line in boolean_branches) for operation in ['editMessage','redactMessage','reactMessage'])
assert 'uniffi_matrix_sdk_ffi_fn_method_client_can_deactivate_account' in execute
assert 'notification_settings.emplace(client,settings.value)' in source['rooms']
assert execute.count('modern_close_notification_settings(w.handle);')==2
for operation in ['setRoomMentionEnabled','setInviteForMeEnabled']:
 assert "native.invoke('"+operation+"',this.handle,enabled?1:0)" in source['wrapper']
argument_branch=source['bridge'].split('static napi_value invoke',1)[1].split('else if(w->operation=="setRoomMentionEnabled"',1)[1].split('\n',1)[0]
assert 'napi_get_value_double' in argument_branch and '(enabled!=0&&enabled!=1)' in argument_branch and 'w->flag=enabled==1' in argument_branch
assert "Text(this.error).id('settings-operation-error')" in source['page']
assert "'feature.qr_code_login': false" in source['flags']
assert 'if(this.qrLoginExperimentEnabled)' in source['generator'] and "id('developer-qr-code-login')" in source['generator']
assert "path.suffix in ('.ets','.ts')" in source['generator']
prepared_core=None
if a.project:
 project=a.project.resolve();core=project/'entry/src/main/ets/core/ElementCoreAndConfig.ts';page=project/'entry/src/main/ets/pages/Index.ets'
 assert core.read_bytes()==(ROOT/paths['flags']).read_bytes(),'Prepared core registry did not refresh with the page'
 declaration=re.search(r'export type ElementFeatureFlagKey\s*=(.*?);',core.read_text(encoding='utf8'),re.S);assert declaration and "'feature.qr_code_login'" in declaration[1]
 assert '@State qrLoginExperimentEnabled: boolean = false;' in page.read_text(encoding='utf8') and "id('developer-qr-code-login')" in page.read_text(encoding='utf8')
 prepared_core=hashlib.sha256(core.read_bytes()).hexdigest();shutil.copy2(core,out/'prepared-core.ts')
assert "message==='Operation is not yet migrated to the modern Matrix SDK: supportsPinnedMessages'" in source['wrapper']
assert "this.deviceVerificationError=(error as Error).message" in source['page']
for name,path in paths.items():shutil.copy2(ROOT/path,out/(name+'-source'+Path(path).suffix))
report={'passed':True,'kind':'planned-modern-product-route-source-preflight','sdkPass':False,'devicePass':False,'fullClientParity':False,'completeTaskPass':False,'selectedRoutesNoKnownFatalUnmigratedOperations':True,'sharedTypeScriptRefreshChecked':True,'preparedCoreRegistrySha256':prepared_core,'routes':routes,'missing':missing,'nonFatalUnmigratedAdapterPaths':{'verificationStatus':'Security displays an explicit adapter error; SAS UI is not claimed','supportsPinnedMessages':'Wrapper explicitly reports this adapter UI unavailable; SDK/server support is not denied'},'deactivateAccountMutationMigrated':False,'sourceSha256':{name:hashlib.sha256((ROOT/path).read_bytes()).hexdigest() for name,path in paths.items()}}
(out/'test-source.py').write_bytes(Path(__file__).read_bytes());(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({key:value for key,value in report.items() if key not in ['routes','sourceSha256','missing']}))
