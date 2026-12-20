"""Real Conversation UI, independent stored ciphertext and linked SDK peer."""
import hashlib,json,secrets,sqlite3,time,urllib.parse

def run_timeline_round(context,peer_bundle,report):
 command=context['command'];dump=context['dump'];tap=context['tap'];wait=context['wait'];text=context['text'];walk=context['walk'];backend=context['backend'];subject=context['bundle'];runtime=context['runtime'];account=context['account']
 def launch(bundle):assert 'start ability successfully' in command('shell','aa','start','-a','EntryAbility','-b',bundle).lower()
 def observed(name,predicate,timeout=90):
  deadline=time.monotonic()+timeout
  while time.monotonic()<deadline:
   tree=dump(name)
   if predicate(tree):return tree
   assert not text(tree,'client-error') and not text(tree,'timeline-error'),'Actual product operation failed; details private'
   assert not text(tree,'peer-room-status').startswith('FAIL '),'Actual peer operation failed; details private'
   time.sleep(.5)
  raise AssertionError('Real SDK timeline milestone timeout')
 def rendered(tree,body):return any(row.get('id','').startswith('message-body-') and row.get('text')==body for row in walk(tree))
 database=sqlite3.connect(runtime/'oauth.sqlite')
 try:owned=[json.loads(value) for value, in database.execute("SELECT value FROM oauth_state WHERE bucket='access'") if json.loads(value).get('user_id','').startswith('@'+account['username']+':')]
 finally:database.close()
 assert len(owned)==2
 headers={'Authorization':'Bearer '+owned[0]['access_token'],'Content-Type':'application/json'}
 tap('security-back','return-to-chats-for-real-timeline');wait('rooms-title')
 tap('new-room','open-create-encrypted-room');tap('new-room-name','set-owned-encrypted-room-name','Owned Timeline '+secrets.token_hex(6));tap('create-room-submit','create-room-through-product-sdk')
 tree=observed('actual-sdk-room-created',lambda t:bool(text(t,'room-details-id')) or context['visible'](t,'rooms-title'))
 room=text(tree,'room-details-id')
 if not room:
  # The product deliberately returns to Chats if its real SDK cache has not
  # received its just-created room yet. Observe the backend, then real refresh.
  status,_,payload=backend.request('GET','/_matrix/client/v3/joined_rooms',headers=headers);assert status==200
  joined=json.loads(payload)['joined_rooms'];assert len(joined)==1;room=joined[0]
  tap('rooms-refresh','refresh-actual-sdk-room-cache');wait('room-'+room);tap('room-'+room,'open-synchronized-product-room');tree=wait('room-details-id')
 assert room.startswith('!') and text(tree,'room-details-id')==room and text(tree,'room-encryption')=='End-to-end encrypted'
 encoded=urllib.parse.quote(room,safe='');path='/_matrix/client/v3/rooms/'+encoded
 status,_,payload=backend.request('GET',path+'/state/m.room.encryption',headers=headers);assert status==200 and json.loads(payload)['algorithm']=='m.megolm.v1.aes-sha2'
 report['productSdkEncryptedRoomCreationPass']=True;report['timelineRoomIdSha256']=hashlib.sha256(room.encode()).hexdigest()
 tap('room-conversation','open-actual-sdk-timeline');wait('timeline-title')
 message='Actual product encrypted message '+secrets.token_hex(16)
 tap('message-input','compose-real-product-message',message);tap('message-send','send-real-product-message')
 observed('actual-product-sent-body',lambda tree:rendered(tree,message))
 def cipher_events():
  status,_,payload=backend.request('GET',path+'/messages?dir=b&limit=50',headers=headers);assert status==200
  events=json.loads(payload).get('chunk',[])
  assert not any(event.get('type')=='m.room.message' for event in events),'Unexpected plaintext message stored by backend'
  result=[event for event in events if event.get('type')=='m.room.encrypted']
  assert all(event['content']['algorithm']=='m.megolm.v1.aes-sha2' and event['content'].get('ciphertext') and message not in json.dumps(event) for event in result)
  return result
 deadline=time.monotonic()+60;events=[]
 while time.monotonic()<deadline:
  events=cipher_events()
  if events:break
  time.sleep(.5)
 assert len(events)==1,'Expected one actual SDK ciphertext message';first=events[0]['event_id']
 report['productTimelineBackendCiphertextPass']=True
 launch(peer_bundle);wait('peer-room-id');tap('peer-room-id','peer-use-actual-room-id',room);tap('peer-room-sync','peer-sync-actual-room');wait('peer-room-status',lambda t:text(t,'peer-room-status')=='PASS actual SDK encrypted room synchronized')
 tap('peer-event-id','peer-use-actual-ciphertext-event-id',first);tap('peer-event-fetch','peer-decrypt-actual-product-message');tree=wait('peer-room-status',lambda t:text(t,'peer-room-status')=='PASS actual SDK event decrypted')
 decoded=json.loads(text(tree,'peer-room-result'));assert decoded['eventId']==first and decoded['body']==message
 report['independentPeerSdkProductMessageDecryptionPass']=True
 reply='Actual independent SDK reply '+secrets.token_hex(16);tap('peer-message','compose-independent-sdk-reply',reply);tap('peer-message-send','send-independent-sdk-reply');wait('peer-room-status',lambda t:text(t,'peer-room-status')=='PASS actual SDK message queued')
 launch(subject);observed('actual-product-peer-reply-rendered',lambda tree:rendered(tree,reply))
 events=cipher_events();assert len(events)==2 and all(reply not in json.dumps(event) for event in events)
 report['productTimelineIndependentSdkReplyRenderedPass']=True
 command('shell','aa','force-stop',subject);launch(subject);wait('rooms-title');tap('room-'+room,'cold-open-encrypted-room');wait('room-details-id');tap('room-conversation','cold-open-sdk-timeline')
 observed('actual-product-cold-decrypted-history',lambda tree:rendered(tree,message) and rendered(tree,reply))
 report['productTimelineColdDecryptedHistoryPass']=True;report['timelineMessageBodySha256']=hashlib.sha256(message.encode()).hexdigest();report['timelineReplyBodySha256']=hashlib.sha256(reply.encode()).hexdigest()
 tap('timeline-details','close-sdk-timeline');wait('room-details-id');tap('room-details-back','return-after-sdk-timeline');wait('rooms-title')
