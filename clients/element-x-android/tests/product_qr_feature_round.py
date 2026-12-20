"""Observe the original-default-off experiment through actual product UI."""
def run_feature_round(context,report):
 tap=context['tap'];wait=context['wait'];dump=context['dump'];walk=context['walk'];visible=context['visible'];command=context['command'];bundle=context['bundle']
 def checked(tree):
  rows=[row for row in walk(tree) if row.get('id')=='developer-qr-code-login'];assert len(rows)==1 and rows[0].get('checked') in ['true','false'];return rows[0]['checked']=='true'
 def developer():
  tap('security-back','feature-return-to-chats');wait('rooms-title');tap('settings-open','feature-open-settings');wait('settings-title');tap('settings-developer-options','open-native-developer-options');return wait('developer-qr-code-login')
 def security():
  tap('developer-settings-back','feature-return-to-settings');wait('settings-title');tap('settings-back','feature-settings-to-chats');wait('rooms-title');tap('security-open','feature-open-security');return wait('security-title')
 context['phase']='product-experimental-qr-default-off'
 assert not visible(dump('qr-entry-disabled-by-default'),'security-link-device');report['productQrFeatureDefaultHiddenObserved']=True
 assert checked(developer()) is False
 tap('developer-qr-code-login','enable-native-qr-experiment');wait('developer-qr-code-login',checked)
 security();wait('security-link-device');report['productQrExperimentEnabledThroughUi']=True
 context['phase']='product-experimental-qr-cold-restore'
 command('shell','aa','force-stop',bundle);output=command('shell','aa','start','-a','EntryAbility','-b',bundle);assert 'start ability successfully' in output.lower();wait('rooms-title');tap('security-open','cold-open-qr-security');wait('security-link-device')
 assert checked(developer()) is True;report['productQrExperimentColdRestorePass']=True
 tap('developer-qr-code-login','disable-native-qr-experiment');wait('developer-qr-code-login',lambda tree:not checked(tree));tree=security();assert not visible(tree,'security-link-device');report['productQrExperimentDisabledHidesLinkPass']=True
 # Establish the accepted task's opt-in precondition with the same real UI.
 assert checked(developer()) is False;tap('developer-qr-code-login','reenable-native-qr-experiment-for-pairing');wait('developer-qr-code-login',checked);security();wait('security-link-device')
 report['productExperimentalQrTaskPreconditionEstablished']=True
