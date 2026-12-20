"""Bind unchanged tested production fragments without rerunning unrelated tests."""
from pathlib import Path
import argparse,hashlib,json
ROOT=Path(__file__).resolve().parents[3];native=ROOT/'clients/element-x-android/native';audits=ROOT/'audits/elementx_modern_20261216'
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def section(path,start,end=None):
 text=path.read_text();begin=text.index(start);return text[begin:text.index(end,begin)] if end else text[begin:]
checks=[]
specifications=[
 ('room-setting-napi','modern-conversation-napi-argument-host-v1','production-source.cpp','matrix_bridge_modern.cpp','else if(w->operation=="setRoomUnread"','\n'),
 ('five-sdk-write-helpers','modern-conversation-sdk-writes-host-v1','production-source.inc','matrix_timeline_modern.inc','static Buffer modern_receipt_type(',None),
 ('close-timeline-lifetime','modern-typing-callback-host-base-v2','timeline-source.inc','matrix_timeline_modern.inc','static void modern_close_timeline(','static std::shared_ptr<ModernTimelineState> modern_current_timeline('),
 ('close-timeline-lifetime-final','modern-typing-callback-host-final-v2','timeline-source.inc','matrix_timeline_modern.inc','static void modern_close_timeline(','static std::shared_ptr<ModernTimelineState> modern_current_timeline('),
]
for name,folder,old_name,current_name,start,end in specifications:
 proof=audits/folder;assert json.loads((proof/'report.json').read_text())['passed'];old=proof/old_name;current=native/current_name
 expected=section(old,start,end);actual=section(current,start,end);assert actual==expected,name;assert expected in (proof/'test.cpp').read_text(),name
 checks.append({'scope':name,'testedFragmentTextSha256':hashlib.sha256(actual.encode()).hexdigest(),'testedSourceSha256':sha(old),'currentSourceSha256':sha(current),'hostReportSha256':sha(proof/'report.json'),'sameNewlineNormalizationAsHostHarness':True})
for version in ['base','final']:
 proof=audits/('modern-typing-callback-host-'+version+'-v2');current=native/'matrix_typing_modern.inc';assert current.read_bytes()==(proof/current.name).read_bytes()
 checks.append({'scope':'complete-typing-module-'+version,'sourceSha256':sha(current),'hostReportSha256':sha(proof/'report.json'),'rawSourceBytesIdentical':True})
report={'passed':True,'kind':'current-conversation-tested-source-subsets','sdkPass':False,'devicePass':False,'newNativeBuildPass':False,'wholeSourceCoverageClaim':False,'checks':checks,'newSourceAreasAwaitingIntegration':['room-list-read-state-attachment','room-details-periodic-read-state-refresh','native-sdk-and-full-product-presence-round']}
(out/'runner.py').write_bytes(Path(__file__).read_bytes());(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({'passed':True,'exactTestedSubsetChecks':len(checks),'wholeSourceCoverageClaim':False,'newNativeBuildPass':False}))
