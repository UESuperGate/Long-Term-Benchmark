"""Real product typing/unread UI and an independent owned REST participant."""
import hashlib,json,secrets,time,urllib.parse
from provision_oauth_device_account import provision

def run_presence_round(context,report):
 tap=context['tap'];wait=context['wait'];dump=context['dump'];text=context['text'];visible=context['visible'];command=context['command'];backend=context['backend'];own=context['who']['user_id'];bundle=context['bundle'];runtime=context['runtime']
 assert backend.url=='http://127.0.0.1:18769','Presence participant requires the owned local backend'
 headers=dict(context['headers']);headers['Content-Type']='application/json'
 participant_runtime=runtime.parent/('elementx-oauth-presencepeer-'+secrets.token_hex(8)+'-private');peer=None;session=None
 def request(method,path,payload=None,auth=None,allowed=(200,)):
  status,_,body=backend.request(method,path,json.dumps(payload).encode() if payload is not None else None,auth or headers);assert status in allowed,'Real presence backend request failed';return status,json.loads(body)
 def observed(stage,predicate):
  deadline=time.monotonic()+60
  while time.monotonic()<deadline:
   tree=dump(stage);context['assert_no_product_error'](tree)
   assert not text(tree,'conversation-error') and not text(tree,'timeline-error'),'Actual conversation operation failed; details private'
   if predicate(tree):return tree
   time.sleep(.5)
  raise AssertionError('Real product presence milestone not observed')
 def eventually(predicate):
  deadline=time.monotonic()+60
  while time.monotonic()<deadline:
   if predicate():return
   time.sleep(.5)
  raise AssertionError('Independent presence backend milestone not observed')
 def launch():
  command('shell','aa','force-stop',bundle);response=command('shell','aa','start','-a','EntryAbility','-b',bundle);assert 'start ability successfully' in response.lower();wait('rooms-title')
 try:
  provision(participant_runtime,context['account']['origin']);peer=json.loads((participant_runtime/'device-account.json').read_text());assert peer['owned'] and not peer.get('deactivated')
  session=backend.login(peer['username'],peer['password'],'OwnedPresencePeer'+secrets.token_hex(4));target=session['user_id'];assert target.split(':',1)[1]==own.split(':',1)[1]
  _,profile=request('GET','/_matrix/client/v3/profile/'+urllib.parse.quote(target,safe=''))
  display=profile.get('displayname');assert display is None or isinstance(display,str),'Unexpected actual participant display name'
  typing_labels={target+' is typing'}
  if display:typing_labels.update({display+' is typing',display+' ('+target+') is typing'})
  auth={'Authorization':'Bearer '+session['access_token'],'Content-Type':'application/json'}
  (context['private']/'additional-presence-runtime.json').write_text(json.dumps({'owned':True,'runtime':str(participant_runtime)}))
  _,joined=request('GET','/_matrix/client/v3/joined_rooms');matches=[room for room in joined['joined_rooms'] if hashlib.sha256(room.encode()).hexdigest()==report['timelineRoomIdSha256']];assert len(matches)==1;room=matches[0]
  base='/_matrix/client/v3/rooms/'+urllib.parse.quote(room,safe='');member=base+'/state/m.room.member/'+urllib.parse.quote(target,safe='')
  tap('room-'+room,'open-real-room-for-presence');wait('room-details-id');tap('room-invite-user','enter-owned-presence-participant',target);tap('room-invite-submit','invite-owned-presence-participant-through-sdk')
  eventually(lambda:request('GET',member,allowed=(200,404))[1].get('membership')=='invite')
  request('POST','/_matrix/client/v3/join/'+urllib.parse.quote(room,safe=''),{},auth);eventually(lambda:request('GET',member,allowed=(200,404))[1].get('membership')=='join')
  tap('room-conversation','open-real-sdk-presence-conversation');wait('timeline-title')
  # The frozen UI starts its genuine callback subscription on its two-second
  # foreground timer. Give it two normal ticks before producing the event;
  # the SDK listener does not replay events that predate subscription.
  time.sleep(4);tree=dump('real-sdk-typing-subscription-ticks');context['assert_no_product_error'](tree);assert visible(tree,'timeline-title')
  typing_path=base+'/typing/'+urllib.parse.quote(target,safe='')
  request('PUT',typing_path,{'typing':True,'timeout':30000},auth)
  observed('real-incoming-typing',lambda tree:text(tree,'room-typing') in typing_labels)
  request('PUT',typing_path,{'typing':False},auth)
  observed('real-incoming-typing-cleared',lambda tree:visible(tree,'timeline-title') and not visible(tree,'room-typing'))
  report['productSdkIncomingTypingAndClearPass']=True
  _,initial=request('GET','/_matrix/client/v3/sync?timeout=0',auth=auth);cursor=initial['next_batch'];assert isinstance(cursor,str) and cursor
  def observed_peer_typing(enabled):
   nonlocal cursor
   _,value=request('GET','/_matrix/client/v3/sync?timeout=0&since='+urllib.parse.quote(cursor,safe=''),auth=auth);cursor=value['next_batch'];assert isinstance(cursor,str) and cursor
   events=value.get('rooms',{}).get('join',{}).get(room,{}).get('ephemeral',{}).get('events',[])
   for event in events:
    if event.get('type')!='m.typing':continue
    users=event.get('content',{}).get('user_ids');assert isinstance(users,list) and all(isinstance(user,str) for user in users)
    if (own in users)==enabled:return True
   return False
  # Retain actual composer focus until the independent peer observes typing;
  # its real onBlur handler deliberately sends false when focus is removed.
  tap('message-input','compose-real-sdk-typing-notice','Owned typing check '+secrets.token_hex(6),hide_keyboard=False);eventually(lambda:observed_peer_typing(True))
  tap('message-input','clear-real-sdk-typing-notice','',hide_keyboard=False);eventually(lambda:observed_peer_typing(False))
  report['productSdkOutgoingTypingAndIndependentBackendPass']=True
  tap('timeline-details','return-for-real-unread-state');wait('room-details-id');wait('room-read-state')
  initial_read_state=text(dump('initial-sdk-read-state'),'room-read-state');assert initial_read_state in ['Read','Unread']
  if initial_read_state=='Unread':tap('room-toggle-read','initial-mark-room-read');wait('room-read-state',lambda tree:text(tree,'room-read-state')=='Read')
  tap('room-toggle-read','mark-room-unread-through-sdk')
  account_data='/_matrix/client/v3/user/'+urllib.parse.quote(own,safe='')+'/rooms/'+urllib.parse.quote(room,safe='')+'/account_data/'
  def unread_matches(expected):
   found=[]
   for kind in ['m.marked_unread','com.famedly.marked_unread']:
    status,value=request('GET',account_data+kind,allowed=(200,404))
    if status==200:
     flag=value.get('unread');assert isinstance(flag,bool),'Invalid actual marked-unread flag';found.append((kind,flag))
   if len(found)==1 and found[0][1]==expected:report['actualMarkedUnreadAccountDataType']=found[0][0];return True
   return False
  eventually(lambda:unread_matches(True));report['productSdkUnreadMutationAndIndependentBackendPass']=True
  launch();tap('rooms-filter-unreads','cold-filter-real-sdk-unreads');wait('room-'+room,timeout=60)
  assert not visible(dump('actual-sdk-unread-filter-data'),'rooms-unread-unavailable')
  tap('room-'+room,'cold-open-actual-unread-room');wait('room-read-state',lambda tree:text(tree,'room-read-state')=='Unread',timeout=60)
  report['productSdkUnreadColdRestoreAndFilterPass']=True
  tap('room-toggle-read','mark-room-read-through-sdk');eventually(lambda:unread_matches(False));report['productSdkMarkReadAndIndependentBackendPass']=True
  launch();tap('rooms-filter-unreads','cold-check-cleared-unread-filter');wait('rooms-empty',lambda tree:text(tree,'rooms-empty')=='No matching unread chats.',timeout=60)
  assert not visible(dump('actual-cleared-sdk-unread-filter-data'),'rooms-unread-unavailable')
  tap('rooms-filter-all','return-real-sdk-all-chats');wait('room-'+room)
  report['productSdkReadColdRestoreAndFilterPass']=True;report['presenceRoundScope']='typing_both_directions_and_unread_only';report['publicPrivateReceiptPrivacyClaim']=False;report['sendQueueFailureRecoveryClaim']=False;report['independentPresenceParticipantAuthentication']='owned_rest_participant_only';report['additionalPresenceUserIdSha256']=hashlib.sha256(target.encode()).hexdigest()
 finally:
  if (participant_runtime/'device-account.json').is_file():
   try:
    if peer is None:peer=json.loads((participant_runtime/'device-account.json').read_text())
    if session is None:session=backend.login(peer['username'],peer['password'],'OwnedPresenceCleanup'+secrets.token_hex(4))
    auth={'Authorization':'Bearer '+session['access_token'],'Content-Type':'application/json'};payload={'erase':False};status,_,body=backend.request('POST','/_matrix/client/v3/account/deactivate',json.dumps(payload).encode(),auth)
    if status==401:
     payload['auth']={'type':'m.login.password','identifier':{'type':'m.id.user','user':peer['username']},'password':peer['password'],'session':json.loads(body).get('session','')};status,_,_=backend.request('POST','/_matrix/client/v3/account/deactivate',json.dumps(payload).encode(),auth)
    report['additionalOwnedPresenceAccountDeactivated']=status==200
    if status==200:peer.update(password='',deactivated=True);(participant_runtime/'device-account.json').write_text(json.dumps(peer))
    assert status==200,'Owned presence participant cleanup failed'
   finally:
    if not report.get('additionalOwnedPresenceAccountDeactivated'):report['additionalOwnedPresenceAccountDeactivated']=False
