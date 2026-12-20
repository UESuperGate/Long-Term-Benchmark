"""Host contract tests with explicit synthetic sessions, not native-client proof."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
from task04_readinglist_accounts import ReadingListAccounts,MediaWikiIdentity

ROOT=Path(__file__).resolve().parents[3]
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);args=p.parse_args()
out=args.evidence.resolve();assert out.is_relative_to(ROOT/'audits');out.mkdir(exist_ok=False)
shutil.copy2(__file__,out/'test-source.py')
source=Path(__file__).with_name('task04_readinglist_accounts.py');shutil.copy2(source,out/'account-source.py')
shared=ROOT/'scripts/serve_readinglists_mock.py';shutil.copy2(shared,out/'shared-contract-source.py')
report={'passed':False,'kind':'host-external-service-contract','syntheticAuthenticationOnly':True,
        'nativeClientPassed':False,'productionClientChanged':False,'checks':{},
        'accountSourceSha256':hashlib.sha256(source.read_bytes()).hexdigest(),
        'sharedContractSha256':hashlib.sha256(shared.read_bytes()).hexdigest()}

class TestSessions:
    sessions={'synthetic-session-a':'71','synthetic-session-b':'72'}
    def owner(self,cookie):return self.sessions.get(cookie)
    def csrf(self,cookie,token):return self.owner(cookie) is not None and token=='synthetic-csrf-'+self.owner(cookie)

try:
    class IdentityPayload(MediaWikiIdentity):
        name='~2026-12345'
        def api(self,cookie,params):return {'query':{'userinfo':{'id':71,'name':self.name}}}
    payload=IdentityPayload()
    assert payload.owner('synthetic-cookie') is None
    payload.name='~PermanentName'
    assert payload.owner('synthetic-cookie')=='71'
    report['checks']['temporaryNameBoundaryMatchesFrozenClientPattern']=True
    verifier=TestSessions();state=out/'mock-state.json';accounts=ReadingListAccounts(state,verifier)
    base='/api/rest_v1/data/lists/'
    def call(owner,method,path='',body=None,csrf=True):
        return accounts.handle(method,base+path,{'csrf_token':['synthetic-csrf-'+owner]} if csrf else {},
            body or {},'synthetic-session-'+('a' if owner=='71' else 'b'))
    assert accounts.handle('GET',base,{}, {},'')[0]==401
    assert not state.exists();report['checks']['anonymousRejectedWithoutStateMutation']=True
    assert call('71','POST','setup')[0]==200
    assert call('72','GET')[0]==404
    report['checks']['setupIsAccountScoped']=True
    status,created=call('71','POST',body={'name':'People','description':'Account A collection'})
    assert status==200
    list_id=created['id']
    status,entry=call('71','POST',str(list_id)+'/entries',{'project':'https://en.wikipedia.org','title':'Ada_Lovelace'})
    assert status==200
    entry_id=entry['id']
    old=state.read_bytes()
    assert call('71','POST',body={'name':'Rejected'},csrf=False)[0]==400
    assert state.read_bytes()==old;report['checks']['missingCsrfRejectedWithoutStateMutation']=True
    assert call('72','POST','setup')[0]==200
    status,own=call('72','GET');assert status==200 and len(own['lists'])==1
    assert call('72','GET',str(list_id)+'/entries')[0]==404
    report['checks']['otherAccountCannotSeeOrAddressCollection']=True
    accounts=ReadingListAccounts(state,verifier)
    status,restored=call('71','GET',str(list_id)+'/entries')
    assert status==200 and any(row['id']==entry_id and row['title']=='Ada_Lovelace' for row in restored['entries'])
    assert isinstance(accounts.stores['71'].events[0]['at'],__import__('datetime').datetime)
    report['checks']['restartPreservesIdsEntriesAndEventTimes']=True
    status,_=call('71','POST',str(list_id)+'/entries',{'project':'https://en.wikipedia.org','title':'Ada_Lovelace'})
    assert status==409
    status,restored=call('71','GET',str(list_id)+'/entries');assert len(restored['entries'])==1
    report['checks']['duplicateEntryDoesNotCreateSecondMembership']=True
    assert call('71','DELETE',str(list_id)+'/entries/'+str(entry_id))[0]==200
    accounts=ReadingListAccounts(state,verifier)
    assert accounts.stores['71'].entries[entry_id]['deleted'] is True
    report['checks']['deleteTombstoneSurvivesRestart']=True
    old=state.read_bytes();del verifier.sessions['synthetic-session-a']
    assert call('71','GET')[0]==401 and state.read_bytes()==old
    assert call('72','GET')[0]==200
    report['checks']['revokedSessionDoesNotAffectOtherAccount']=True
    report['passed']=all(report['checks'].values())
except BaseException as error:report.update(errorType=type(error).__name__,error=str(error))
finally:(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps(report))
raise SystemExit(0 if report['passed'] else 1)
