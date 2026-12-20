"""Small real-product OAuth/cold-owner/logout diagnostic, with no HTTP logout."""
def run_signout_probe(context,report):
 command=context['command'];bundle=context['bundle'];wait=context['wait'];text=context['text'];tap=context['tap'];backend=context['backend'];headers=context['headers'];who=context['who']
 report['signoutProbeStage']='cold_owner_restore'
 command('shell','aa','force-stop',bundle);response=command('shell','aa','start','-a','EntryAbility','-b',bundle);assert 'start ability successfully' in response.lower()
 tree=wait('rooms-title');assert text(tree,'signed-in-account')==who['user_id']
 status,_,_=backend.request('GET','/_matrix/client/v3/account/whoami',headers=headers);report['preSdkLogoutIndependentWhoamiStatus']=status;assert status==200
 report['sdkSignoutProbeColdOwnerIdentityPass']=True;report['signoutProbeStage']='actual_product_sdk_logout';report['productSignOutActionAttempted']=True
 tap('logout','diagnostic-real-product-sdk-signout');wait('homeserver-address')
 report['signoutProbeStage']='independent_post_logout_whoami'
 status,_,_=backend.request('GET','/_matrix/client/v3/account/whoami',headers=headers);report['postSdkLogoutIndependentWhoamiStatus']=status;assert status==401
 report['productSignOutRevokesRealSession']=True;report['signoutProbeStage']='complete';report['qrFlowExecuted']=False;report['membersFlowExecuted']=False
