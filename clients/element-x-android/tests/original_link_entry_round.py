"""Original UI entry and desktop notice only; never opens a camera.

Callbacks are the original APK driver's real accessibility/input operations.
Notification/analytics opt-ins are declined. Unknown FTUE states fail closed.
"""
import re

def run(wait,tap,command,matches,report):
 def reveal(label,stage,towards_top=False):
  for attempt in range(16):
   tree=wait(stage+'-'+str(attempt),lambda t:any(n.get('package')=='io.element.android.x.debug' for n in t.iter('node')))
   if any(matches(n,label) and n.get('enabled')=='true' for n in tree.iter('node')):return tree
   dimensions=re.findall(r'(\d+)x(\d+)',command('shell','wm','size'));assert dimensions
   width,height=map(int,dimensions[-1]);up=bool(towards_top) if attempt<8 else not towards_top
   command('shell','input','swipe',width//2,height//3 if up else height*3//4,width//2,height*3//4 if up else height//3,400)
  raise AssertionError('Original requested settings control not visible')
 def qr_checked(tree):
  parents={child:parent for parent in tree.iter() for child in parent}
  labels=[n for n in tree.iter('node') if matches(n,'QR Code Login')];assert len(labels)==1
  node=labels[0]
  while node is not None:
   candidates=[row for row in node.iter('node') if row.get('checkable')=='true']
   if len(candidates)==1:
    assert candidates[0].get('checked') in ['true','false'];return candidates[0].get('checked')=='true'
   node=parents.get(node)
  raise AssertionError('Original QR experiment checkbox state unavailable')
 notification='Allow notifications and never miss a message'
 for index in range(4):
  tree=wait('original-finish-ftue-'+str(index),lambda t:any(matches(n,'Chats') or matches(n,notification) or n.get('text','').startswith('Help improve ') for n in t.iter('node')))
  if any(matches(n,'Chats') for n in tree.iter('node')):break
  if any(matches(n,notification) for n in tree.iter('node')):
   tap('Not now','original-decline-notifications')
  elif any(n.get('text','').startswith('Help improve ') for n in tree.iter('node')):
   tap('Not now','original-decline-analytics')
  else:raise AssertionError('Unknown original FTUE state')
 else:raise AssertionError('Original FTUE did not finish')
 report['originalChatsUiPass']=True
 tap('home_screen-settings','original-open-settings')
 # Both exact original versions default this experiment off and expose it in
 # Developer options (not Labs). Change only this disposable app's real UI.
 reveal('Developer options','original-settings-developer')
 tap('Developer options','original-open-developer-options')
 tree=reveal('QR Code Login','original-find-qr-experiment')
 assert qr_checked(tree) is False,'Original QR experiment did not begin at its frozen default'
 report['originalQrExperimentDefaultDisabledObserved']=True
 tap('QR Code Login','original-enable-qr-experiment')
 wait('original-qr-experiment-enabled',qr_checked)
 report['originalQrExperimentEnabledThroughUi']=True;report['originalDefaultQrEntryClaim']=False
 command('shell','input','keyevent','4')
 label='Link new device'
 reveal(label,'original-settings-link',towards_top=True)
 tap(label,'original-open-link-new-device')
 title='What type of device do you want to link?'
 tree=wait('original-link-root',lambda t:all(any(matches(n,label) for n in t.iter('node')) for label in [title,'Mobile device','Desktop computer']))
 report['originalLinkSupportedRootUiPass']=True
 tap('Desktop computer','original-link-desktop-choice')
 wait('original-link-desktop-notice',lambda t:any(matches(n,'Ready to scan') for n in t.iter('node')))
 report['originalDesktopInstructionsUiPass']=True
 report['cameraOpened']=False;report['originalQrPairingClaim']=False
 command('shell','input','keyevent','4')
 wait('original-link-root-after-desktop-back',lambda t:all(any(matches(n,label) for n in t.iter('node')) for label in [title,'Mobile device','Desktop computer']))
 report['originalDesktopBackToDeviceChoicePass']=True
