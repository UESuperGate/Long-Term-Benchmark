"""Inventory literal shared-client operations; this is not a parity test."""
from pathlib import Path
import argparse,hashlib,json,re
ROOT=Path(__file__).resolve().parents[3]
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
wrapper=ROOT/'clients/element-x-android/harmony/entry/src/main/ets/platform/MatrixClient.ets';bridge=ROOT/'clients/element-x-android/native/matrix_bridge_modern.cpp'
shared=wrapper.read_text(encoding='utf8');native=bridge.read_text(encoding='utf8');execute=native.split('static void execute',1)[1].split('static void complete',1)[0]
implemented=set(re.findall(r'w.operation=="([A-Za-z0-9]+)"',execute));literal=set(re.findall(r"native\.invoke\('([A-Za-z0-9]+)'",shared))
families={
 'membersAndProfile':['members','userProfile','isUserBlocked','blockUser','unblockUser','startDirectRoom','getMediaFile','kickMember','banMember','unbanMember'],
 'conversationWrites':['sendMessage','replyMessage','editMessage','redactMessage','reactMessage','retryMessages','typingNotice','typingUsers','markRoomRead','setRoomUnread','timelineReadReceipt','sendHtml'],
 'pinnedAndForwarding':['supportsPinnedMessages','openPinnedTimeline','pinnedTimeline','canPinEvents','pinnedRedactionPermissions','pinnedEventSource','redactPinnedEvent','forwardPinnedEvent','pinEvent','unpinEvent','focusTimelineEvent','focusedTimeline','closeFocusedTimeline'],
 'media':['getMediaContent','getMediaFile','sendFile','sendVoiceMessage','sendImage'],
 'verificationAndIdentity':['verificationStatus','startIdentityReset','finishIdentityReset','cancelIdentityReset'],
 'accountAndSettings':['canDeactivateAccount','deactivateAccount','displayName','setDisplayName','notificationRules','setRoomMentionEnabled','setInviteForMeEnabled','setDefaultEncryptedNotificationMode'],
}
known_dynamic={'pinEvent','unpinEvent','blockUser','unblockUser','kickMember','banMember','unbanMember'}
assert all("'"+value+"'" in shared for value in known_dynamic)
assert all(value in literal or value in known_dynamic for values in families.values() for value in values)
report={'kind':'modern-shared-client-operation-source-inventory','inventoryOnly':True,'sdkPass':False,'devicePass':False,'fullClientParity':False,'completeTaskPass':False,'literalWrapperOperations':sorted(literal),'mappedLiteralOperations':sorted(literal&implemented),'unmappedLiteralOperations':sorted(literal-implemented),'dynamicOperationEnumerationComplete':False,'proposedDomainFollowup':{name:{'mappedNames':[value for value in values if value in implemented],'unmappedNames':[value for value in values if value not in implemented]} for name,values in families.items()},'wrapperSha256':hashlib.sha256(wrapper.read_bytes()).hexdigest(),'bridgeSha256':hashlib.sha256(bridge.read_bytes()).hexdigest()}
pending=[bridge];seen=set();dependencies={};missing=set()
while pending:
 current=pending.pop()
 if current in seen:continue
 seen.add(current)
 for name in re.findall(r'#include "([^"]+)"',current.read_text(encoding='utf8')):
  path=(current.parent/name).resolve();assert path.is_relative_to(bridge.parent.resolve())
  if not path.is_file():missing.add(name);continue
  dependencies[path.relative_to(bridge.parent.resolve()).as_posix()]=hashlib.sha256(path.read_bytes()).hexdigest();pending.append(path)
report['nativeDependencySha256']=dependencies;report['generatedLocalIncludesNotPresentInCanonicalSource']=sorted(missing);report['nativeSourceDependencyEnumerationComplete']=not missing
(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');(out/'runner.py').write_bytes(Path(__file__).read_bytes());(out/'wrapper-source.ets').write_bytes(wrapper.read_bytes());(out/'bridge-source.cpp').write_bytes(bridge.read_bytes());print(json.dumps({'inventoryOnly':True,'mappedLiteralOperationCount':len(literal&implemented),'unmappedLiteralOperationCount':len(literal-implemented),'unmappedLiteralOperations':sorted(literal-implemented)}))
