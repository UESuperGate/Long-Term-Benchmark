"""Actual product settings/profile UI and independent real backend checks."""
import hashlib,json,secrets,sqlite3,time,urllib.parse

PROFILES='org.matrix.msc4262.profiles'

def acknowledged_owner_sync_states(database,authorization,user):
 db=sqlite3.connect(database)
 try:
  states=[]
  for value,binding in db.execute('SELECT value,binding FROM empty_native_sync_pos WHERE acknowledged>0'):
   state=json.loads(value);expected=hashlib.sha256((authorization+'\0'+state.get('connection_id','')).encode()).hexdigest()
   if binding==expected and state.get('user_id')==user:states.append(state)
  return states
 finally:db.close()

def run_profile_round(context,report):
 tap=context['tap'];wait=context['wait'];text=context['text'];command=context['command'];backend=context['backend'];headers=dict(context['headers']);headers['Content-Type']='application/json';account=context['account'];runtime=context['runtime'];bundle=context['bundle'];own=context['who']['user_id']
 profile_path='/_matrix/client/v3/profile/'+urllib.parse.quote(own,safe='')
 def request(method,path,payload=None):
  status,_,body=backend.request(method,path,json.dumps(payload).encode() if payload is not None else None,headers);assert status==200,'Actual profile backend request failed';return json.loads(body)
 def server_confirmed_profile(name):
  # Tokens/positions/user IDs remain private. Only a boolean escapes. An
  # acknowledged response proves the client continued with this exact state;
  # this is a transport observation, not a fabricated SDK callback.
  return any(state.get('profile_delivered',{}).get(own,{}).get('displayname')==name for state in acknowledged_owner_sync_states(runtime/'oauth.sqlite',headers['Authorization'],own))
 tap('settings-open','open-real-product-profile-settings');wait('settings-title')
 first='Product profile '+secrets.token_hex(12)
 tap('settings-display-input','enter-owned-display-name',first);tap('settings-display-save','save-display-name-through-sdk');wait('settings-display-name',lambda tree:text(tree,'settings-display-name')==first)
 check=request('GET',profile_path);assert check['displayname']==first
 report['productSdkDisplayNameWriteAndIndependentReadPass']=True
 second='Independent profile '+secrets.token_hex(12)
 request('PUT',profile_path+'/displayname',{'displayname':second})
 sdk_version=context['target']['sdkVersion'];assert sdk_version in ['26.05.6','26.08.19']
 if sdk_version=='26.08.19':
  deadline=time.monotonic()+60
  while time.monotonic()<deadline and not server_confirmed_profile(second):time.sleep(.5)
  assert server_confirmed_profile(second),'SDK did not acknowledge actual profile extension update'
  report['productNativeProfilesIncrementAcknowledgedPass']=True
 else:
  # The frozen base factory does not request this extension. Do not disable it
  # on final or accidentally accept the linked final peer's different token.
  states=acknowledged_owner_sync_states(runtime/'oauth.sqlite',headers['Authorization'],own)
  assert states and all(state.get('extensions',{}).get(PROFILES,{}).get('enabled') is not True for state in states)
  report['baseSdkProfilesExtensionAbsentFromAcknowledgedSync']=True
  report['productNativeProfilesIncrementAcknowledgedPass']=False
 tap('settings-refresh','read-independent-profile-through-product-sdk');wait('settings-display-name',lambda tree:text(tree,'settings-display-name')==second)
 report['productSdkIndependentDisplayNameRefreshPass']=True
 rules=request('GET','/_matrix/client/v3/pushrules/')['global']
 invite=next(rule for rule in rules['override'] if rule['rule_id']=='.m.rule.invite_for_me')
 tree=wait('settings-notif-invite');assert text(tree,'settings-notif-invite')=='Invites for me: '+('on' if invite['enabled'] else 'off')
 tap('settings-notif-toggle-invite','mutate-real-sdk-invite-rule');wait('settings-notif-invite',lambda tree:text(tree,'settings-notif-invite')=='Invites for me: '+('off' if invite['enabled'] else 'on'))
 updated=request('GET','/_matrix/client/v3/pushrules/')['global'];after=next(rule for rule in updated['override'] if rule['rule_id']=='.m.rule.invite_for_me');assert after['enabled'] is not invite['enabled']
 report['productSdkInviteRuleMutationAndBackendPass']=True
 for control,mode,notifies in [('settings-notif-mentions-only','MENTIONS_AND_KEYWORDS_ONLY',False),('settings-notif-all-messages','ALL_MESSAGES',True)]:
  tap(control,'set-real-sdk-default-'+mode.lower());wait('settings-notif-default',lambda tree:text(tree,'settings-notif-default')=='Encrypted default: '+mode)
  underlying=request('GET','/_matrix/client/v3/pushrules/')['global'];encrypted=next(rule for rule in underlying['underride'] if rule['rule_id']=='.m.rule.encrypted')
  assert bool(encrypted['enabled'] and 'notify' in encrypted['actions'])==notifies
 report['productSdkEncryptedDefaultModesAndBackendPass']=True
 command('shell','aa','force-stop',bundle);launch=command('shell','aa','start','-a','EntryAbility','-b',bundle);assert 'start ability successfully' in launch.lower();wait('rooms-title');tap('settings-open','cold-open-real-product-settings')
 wait('settings-display-name',lambda tree:text(tree,'settings-display-name')==second);wait('settings-notif-invite',lambda tree:text(tree,'settings-notif-invite')=='Invites for me: '+('on' if after['enabled'] else 'off'))
 wait('settings-notif-default',lambda tree:text(tree,'settings-notif-default')=='Encrypted default: ALL_MESSAGES')
 report['productProfileAndNotificationColdRestorePass']=True
 report['productProfileDisplayNameSha256']=hashlib.sha256(second.encode()).hexdigest();report['profileStatusAndCallCustomFieldsClaim']=False
 tap('settings-back','return-after-real-profile-settings');wait('rooms-title')
