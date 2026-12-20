"""Real People/invite/moderation UI and a disposable independent REST participant."""
import hashlib,json,re,secrets,time,urllib.parse
from provision_oauth_device_account import provision

def member_confirmation_titles(label,target,profile):
 names={target};display=profile.get('displayname')
 assert display is None or isinstance(display,str),'Unexpected actual member display name type'
 if display:names.add(display)
 return {label+' '+name+'?' for name in names}

def dialog_button_bounds(tree,titles,label):
 parents={};nodes=[]
 def visit(node,parent=None):
  nodes.append(node)
  if parent is not None:parents[id(node)]=parent
  for child in node.get('children',[]):visit(child,node)
 visit(tree)
 selected=[node for node in nodes if node.get('attributes',{}).get('text') in titles and node.get('attributes',{}).get('visible')!='false'];assert len(selected)==1,'Expected the actual owned-member confirmation title'
 ancestor=parents.get(id(selected[0]))
 while ancestor is not None:
  descendants=[]
  def collect(node):
   descendants.append(node)
   for child in node.get('children',[]):collect(child)
  collect(ancestor);inside={id(node) for node in descendants};candidates=set();label_seen=False
  assert not any(node.get('attributes',{}).get('id')=='members-title' for node in descendants),'Native confirmation was not isolated from the background People view'
  for node in descendants:
   attrs=node.get('attributes',{})
   if attrs.get('text')!=label or attrs.get('visible')=='false':continue
   label_seen=True
   while node is not None and id(node) in inside:
    attrs=node.get('attributes',{})
    if attrs.get('clickable')=='true' and attrs.get('enabled')=='true' and attrs.get('type') in ['Button','Text']:
     box=tuple(map(int,re.findall(r'-?\d+',attrs.get('bounds',''))))
     if len(box)==4 and box[2]>box[0] and box[3]>box[1]:candidates.add(box)
     break
    node=parents.get(id(node))
  if label_seen:
   assert len(candidates)==1,'Ambiguous native confirmation button';return next(iter(candidates))
  ancestor=parents.get(id(ancestor))
 raise AssertionError('Actual native confirmation button unavailable')

def run_members_round(context,report):
 tap=context['tap'];wait=context['wait'];text=context['text'];dump=context['dump'];command=context['command'];backend=context['backend'];headers=dict(context['headers']);headers['Content-Type']='application/json';own=context['who']['user_id'];bundle=context['bundle'];private=context['private'];runtime=context['runtime']
 assert backend.url=='http://127.0.0.1:18769','Member participant is restricted to the owned local backend'
 peer_runtime=runtime.parent/('elementx-oauth-memberpeer-'+secrets.token_hex(8)+'-private');created=False;peer=None;session=None
 def request(method,path,payload=None,auth=None,allowed=(200,)):
  status,_,body=backend.request(method,path,json.dumps(payload).encode() if payload is not None else None,auth or headers);assert status in allowed,'Real member backend request failed';return status,json.loads(body)
 def eventually(predicate,message):
  deadline=time.monotonic()+60
  while time.monotonic()<deadline:
   if predicate():return
   time.sleep(.5)
  raise AssertionError(message)
 try:
  provision(peer_runtime,context['account']['origin']);created=True;peer=json.loads((peer_runtime/'device-account.json').read_text());assert peer['owned'] and not peer.get('deactivated')
  session=backend.login(peer['username'],peer['password'],'OwnedMemberPeer'+secrets.token_hex(4));target=session['user_id'];assert target.split(':',1)[1]==own.split(':',1)[1]
  peer_headers={'Authorization':'Bearer '+session['access_token'],'Content-Type':'application/json'}
  (private/'additional-member-runtime.json').write_text(json.dumps({'owned':True,'runtime':str(peer_runtime)}))
  _,rooms=request('GET','/_matrix/client/v3/joined_rooms');assert len(rooms['joined_rooms'])==1;room=rooms['joined_rooms'][0];base='/_matrix/client/v3/rooms/'+urllib.parse.quote(room,safe='')
  member_path=base+'/state/m.room.member/'+urllib.parse.quote(target,safe='')
  def membership():
   status,value=request('GET',member_path,allowed=(200,404));return value.get('membership') if status==200 else None
  def observe_member(expected):
   # Observe the production five-second refresh and genuine room subscription;
   # do not keep pressing Refresh to conceal a missing SDK update stream.
   return wait('member-state-'+target,lambda tree:text(tree,'member-state-'+target)==expected,timeout=60)
  def confirmation(label,button=None):
   _,profile=request('GET','/_matrix/client/v3/profile/'+urllib.parse.quote(target,safe=''));titles=member_confirmation_titles(label,target,profile)
   deadline=time.monotonic()+10;box=None
   while time.monotonic()<deadline:
    tree=dump('native-member-confirmation-'+label.lower())
    try:box=dialog_button_bounds(tree,titles,button or label);break
    except AssertionError:time.sleep(.25)
   assert box is not None,'Actual owned-member native confirmation was unavailable or ambiguous'
   result=command('shell','uitest','uiInput','click',(box[0]+box[2])//2,(box[1]+box[3])//2);assert result.strip().lower()=='no error'
   report['actions'].append({'step':'native-member-'+label.lower()+'-'+('cancel' if button else 'confirm'),'mode':'arkts_uitest_native_dialog','targetId':'owned-member-'+hashlib.sha256(target.encode()).hexdigest()[:20],'performed':True})
   deadline=time.monotonic()+10
   while time.monotonic()<deadline:
    current=dump('native-member-confirmation-dismissed-'+label.lower())
    if not any(row.get('text') in titles and row.get('visible')!='false' for row in context['walk'](current)):break
    time.sleep(.25)
   else:raise AssertionError('Actual native member confirmation did not close')
  def invite():
   tap('room-invite-user','enter-owned-member-invitation',target);tap('room-invite-submit','invite-through-real-product-sdk');eventually(lambda:membership()=='invite','Real SDK invitation was not stored by backend')
  tap('room-'+room,'open-real-room-for-people');wait('room-details-id');invite();report['productSdkOwnedUserInvitationAndBackendPass']=True
  request('POST','/_matrix/client/v3/join/'+urllib.parse.quote(room,safe=''),{},peer_headers);eventually(lambda:membership()=='join','Independent owned participant did not join')
  tap('room-members','open-real-sdk-people');observe_member('Joined')
  _,power=request('GET',base+'/state/m.room.power_levels');_,creation=request('GET',base+'/state/m.room.create');version=creation.get('room_version','1');assert version.isdecimal(),'Unrecognized actual room version'
  owner_level=power.get('users',{}).get(own,power.get('users_default',0));target_level=power.get('users',{}).get(target,power.get('users_default',0));assert target_level<50
  infinite=int(version)>=12
  expected_role='Creator · Infinite' if infinite else ('Administrator' if owner_level>=100 else 'Moderator' if owner_level>=50 else 'Member')+' · '+str(owner_level)
  wait('member-role-'+own,lambda tree:text(tree,'member-role-'+own)==expected_role);wait('member-role-'+target,lambda tree:text(tree,'member-role-'+target)=='Member · '+str(target_level))
  report['productSdkMemberRolesAndIndependentPowerLevelsPass']=True
  tap('member-reason','enter-owned-member-moderation-reason','Owned moderation check')
  tap('member-kick-'+target,'open-native-remove-confirmation');confirmation('Remove','Cancel');assert membership()=='join';report['productNativeMemberRemovalCancelPass']=True
  tap('member-kick-'+target,'remove-owned-participant-through-sdk');confirmation('Remove');eventually(lambda:membership()=='leave','Real SDK kick did not change backend membership');observe_member('Left');report['productSdkMemberKickAndBackendPass']=True
  tap('member-ban-'+target,'ban-owned-participant-through-sdk');confirmation('Ban');eventually(lambda:membership()=='ban','Real SDK ban did not change backend membership');observe_member('Banned')
  status,_=request('POST','/_matrix/client/v3/join/'+urllib.parse.quote(room,safe=''),{},peer_headers,allowed=(403,));assert status==403;report['productSdkMemberBanAndIndependentJoinRejectedPass']=True
  tap('member-unban-'+target,'unban-owned-participant-through-sdk');confirmation('Unban');eventually(lambda:membership()=='leave','Real SDK unban did not change backend membership');observe_member('Left');report['productSdkMemberUnbanAndBackendPass']=True
  tap('members-back','return-for-real-reinvitation');wait('room-details-id');invite();request('POST','/_matrix/client/v3/join/'+urllib.parse.quote(room,safe=''),{},peer_headers);eventually(lambda:membership()=='join','Owned participant could not rejoin after unban')
  tap('room-members','reopen-real-people-after-unban');observe_member('Joined');tap('members-back','return-after-real-member-operations');tap('room-details-back','return-after-real-member-round');wait('rooms-title')
  command('shell','aa','force-stop',bundle);launch=command('shell','aa','start','-a','EntryAbility','-b',bundle);assert 'start ability successfully' in launch.lower();wait('rooms-title');tap('room-'+room,'cold-open-room-for-members');wait('room-details-id');tap('room-members','cold-open-actual-sdk-members');observe_member('Joined');wait('member-role-'+own,lambda tree:text(tree,'member-role-'+own)==expected_role)
  report['productSdkMemberOperationsColdRestorePass']=True;report['memberProductionAutomaticRefreshObserved']=True;report['memberDriverManualRefreshPressed']=False;report['independentMemberParticipantAuthentication']='owned_rest_participant_only';report['additionalMemberUserIdSha256']=hashlib.sha256(target.encode()).hexdigest()
  tap('members-back','return-after-cold-members');tap('room-details-back','return-to-chats-after-cold-members');wait('rooms-title')
 finally:
  if created or (peer_runtime/'device-account.json').is_file():
   try:
    if peer is None:peer=json.loads((peer_runtime/'device-account.json').read_text())
    if session is None:session=backend.login(peer['username'],peer['password'],'OwnedMemberCleanup'+secrets.token_hex(4))
    auth={'Authorization':'Bearer '+session['access_token'],'Content-Type':'application/json'};payload={'erase':False};status,_,body=backend.request('POST','/_matrix/client/v3/account/deactivate',json.dumps(payload).encode(),auth)
    if status==401:
     payload['auth']={'type':'m.login.password','identifier':{'type':'m.id.user','user':peer['username']},'password':peer['password'],'session':json.loads(body).get('session','')};status,_,_=backend.request('POST','/_matrix/client/v3/account/deactivate',json.dumps(payload).encode(),auth)
    report['additionalOwnedMemberAccountDeactivated']=status==200
    if status==200:peer.update(password='',deactivated=True);(peer_runtime/'device-account.json').write_text(json.dumps(peer))
    assert status==200,'Owned member participant cleanup failed'
   finally:
    if not report.get('additionalOwnedMemberAccountDeactivated'):report['additionalOwnedMemberAccountDeactivated']=False
