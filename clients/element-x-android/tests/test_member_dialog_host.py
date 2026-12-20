"""Confirmation selection must never fall through to a background Remove button."""
from pathlib import Path
import argparse,copy,hashlib,json
from product_members_round import dialog_button_bounds,member_confirmation_titles
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
def node(text='',kind='Column',bounds='[0,0][1000,2200]',enabled='true',clickable='false',identity='',children=None):return {'attributes':{'text':text,'type':kind,'bounds':bounds,'enabled':enabled,'clickable':clickable,'visible':'true','id':identity},'children':children or []}
def button(text,bounds,enabled='true'):return node(kind='Button',bounds=bounds,clickable='true',enabled=enabled,children=[node(text,'Text',bounds=bounds)])
title='Remove owned participant?';cancel='[110,1000][400,1100]';remove='[600,1000][890,1100]'
background=node(children=[node('People',identity='members-title'),button('Remove','[0,300][300,400]')])
dialog=node(children=[node(title),node(children=[button('Cancel',cancel),button('Remove',remove)])])
tree=node(children=[background,dialog]);report={'passed':False,'kind':'native-member-confirmation-selector-host','syntheticHierarchy':True,'sdkPass':False,'devicePass':False,'completeTaskPass':False}
try:
 assert dialog_button_bounds(tree,{title},'Remove')==(600,1000,890,1100)
 assert dialog_button_bounds(tree,{title},'Cancel')==(110,1000,400,1100)
 assert member_confirmation_titles('Remove','@owned:test',{'displayname':None})=={'Remove @owned:test?'}
 assert member_confirmation_titles('Remove','@owned:test',{})=={'Remove @owned:test?'}
 assert member_confirmation_titles('Remove','@owned:test',{'displayname':''})=={'Remove @owned:test?'}
 assert member_confirmation_titles('Remove','@owned:test',{'displayname':'Owned member'})=={'Remove @owned:test?','Remove Owned member?'}
 cases=[]
 disabled=copy.deepcopy(tree);disabled['children'][1]['children'][1]['children'][1]['attributes']['enabled']='false';cases.append(disabled)
 missing=copy.deepcopy(tree);missing['children'][1]['children'][1]['children'].pop();cases.append(missing)
 ambiguous=copy.deepcopy(tree);ambiguous['children'][1]['children'][1]['children'].append(button('Remove','[600,1200][890,1300]'));cases.append(ambiguous)
 wrong_title=copy.deepcopy(tree);wrong_title['children'][1]['children'][0]['attributes']['text']='Remove unrelated participant?';cases.append(wrong_title)
 for value in cases:
  try:dialog_button_bounds(value,{title},'Remove')
  except AssertionError:continue
  raise AssertionError('Unsafe native confirmation hierarchy was accepted')
 report.update(passed=True,cases=10,nullableAndMissingAndEmptyDisplayNamesHandled=True,backgroundButtonNeverSelected=True,disabledMissingAmbiguousAndWrongTitleRejected=True)
finally:
 source=Path(__file__).with_name('product_members_round.py');report['productionSourceSha256']=hashlib.sha256(source.read_bytes()).hexdigest();(out/'production-source.py').write_bytes(source.read_bytes());(out/'runner.py').write_bytes(Path(__file__).read_bytes());(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
