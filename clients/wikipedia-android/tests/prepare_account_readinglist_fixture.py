"""Prepare an external account fixture through authenticated HTTP only.

No client files, Room, Library, preferences or SDK state are written. The
independent cold test represents another device having saved these entries.
"""
import http.cookiejar
import json
from pathlib import Path
import re
import urllib.parse
import urllib.request

ROOT=Path(__file__).resolve().parents[3]


def seed_three_languages(origin, evidence):
    assert re.fullmatch(r'http://127\.0\.0\.1:\d+',origin)
    evidence=Path(evidence).resolve()
    assert evidence.is_relative_to(ROOT/'audits')
    evidence.mkdir(exist_ok=False)
    private=ROOT/'_sources/integration-services/private'
    username=(private/'mediawiki-batchb-username.txt').read_text(encoding='utf8').strip()
    password=(private/'mediawiki-batchb-password.txt').read_text(encoding='utf8').strip()
    jar=http.cookiejar.CookieJar()
    opener=urllib.request.build_opener(urllib.request.ProxyHandler({}),urllib.request.HTTPCookieProcessor(jar))
    report={'passed':False,'externalServiceFixtureOnly':True,'clientPersistenceInjected':False,
            'realAccountCookieAndCsrfVerification':True,'credentialOrCookieValuesStored':False,
            'requests':[],'loggedOutOwnPreparationSession':False}
    logged_in=False

    def wiki(parameters,post=False):
        encoded=urllib.parse.urlencode({'format':'json','formatversion':2,**parameters})
        url='http://127.0.0.1:18765/w/api.php'
        request=urllib.request.Request(url if post else url+'?'+encoded,
            data=encoded.encode() if post else None,
            headers={'Content-Type':'application/x-www-form-urlencoded','User-Agent':'LTB-Wiki-External-Cold-Fixture/1.0'})
        with opener.open(request,timeout=45) as response:
            report['requests'].append({'boundary':'real-mediawiki','action':parameters['action'],'httpStatus':response.status})
            return json.load(response)

    def rest(method,path='',body=None):
        # This HTTP fixture has the same identity verifier as the client-facing
        # service. Sending our own verified session to this owned loopback
        # origin never bypasses its userinfo or CSRF checks.
        cookie='; '.join(item.name+'='+item.value for item in jar if item.domain in ['127.0.0.1','localhost','localhost.local'])
        url=origin+'/api/rest_v1/data/lists/'+path
        if method!='GET':url+='?'+urllib.parse.urlencode({'csrf_token':csrf})
        request=urllib.request.Request(url,method=method,
            data=json.dumps(body or {}).encode() if method!='GET' else None,
            headers={'Cookie':cookie,'Content-Type':'application/json','User-Agent':'LTB-Wiki-External-Cold-Fixture/1.0'})
        with opener.open(request,timeout=45) as response:
            report['requests'].append({'boundary':'account-readinglists-mock','method':method,'path':path,'httpStatus':response.status})
            return json.load(response)

    try:
        with opener.open(origin+'/_ltb_gateway_health',timeout=10) as response:health=json.load(response)
        assert health['exclusiveBind'] and health['readingListsContract']=='account-v1'
        assert health['readingListsNetworkGateEnabled'] and not health['controlledSetup401Once']
        token=wiki({'action':'query','meta':'tokens','type':'login'})['query']['tokens']['logintoken']
        result=wiki({'action':'clientlogin','username':username,'password':password,
                     'logintoken':token,'loginreturnurl':'http://127.0.0.1:18765/w/'},True)
        assert result.get('clientlogin',{}).get('status')=='PASS'
        logged_in=True
        user=wiki({'action':'query','meta':'userinfo'})['query']['userinfo']
        assert user.get('name')==username and user.get('id',0)>0 and 'anon' not in user
        csrf=wiki({'action':'query','meta':'tokens'})['query']['tokens']['csrftoken']
        if health.get('apiNetworkGateEnabled'):
            with opener.open(origin+'/w/api.php?action=query&format=json&formatversion=2&meta=userinfo',timeout=30) as response:
                observed=json.load(response)['query']['userinfo']
                assert response.status==200 and observed.get('name')==username and observed.get('id',0)>0 and 'anon' not in observed
                report['actualGatewayPermanentAccountObserved']=True
        rest('POST','setup',{})
        default=next(row for row in rest('GET')['lists'] if row.get('default'))
        people=rest('POST','',{'name':'People','description':'External cold fixture'})['id']
        places=rest('POST','',{'name':'Places','description':'External cold fixture'})['id']
        inputs=[(default['id'],'http://localhost','Ada_Lovelace'),
                (default['id'],'http://localhost','Paris'),
                (people,'http://localhost','Ada_Lovelace'),
                (places,'http://localhost:81','Paris')]
        for list_id,project,title in inputs:rest('POST',str(list_id)+'/entries',{'project':project,'title':title})
        actual=[]
        for row in rest('GET')['lists']:
            for entry in rest('GET',str(row['id'])+'/entries')['entries']:
                actual.append((row['id'],entry['project'],entry['title']))
        assert sorted(actual)==sorted(inputs)
        report.update(passed=True,realPreparationLoginVerified=True,membershipCount=4,distinctArticleCount=3,
                      memberships=[{'listId':list_id,'project':project,'title':title} for list_id,project,title in inputs],
                      expectedClientIdentities=['en:Ada_Lovelace','en:Paris','fr:Paris'])
    except BaseException as error:
        report.update(errorType=type(error).__name__,passed=False)
        # Exception URLs can contain CSRF query values. Never serialize them.
        raise RuntimeError('Authenticated external cold fixture preparation failed: '+type(error).__name__) from None
    finally:
        if logged_in:
            try:
                token=wiki({'action':'query','meta':'tokens'})['query']['tokens']['csrftoken']
                wiki({'action':'logout','token':token},True)
                user=wiki({'action':'query','meta':'userinfo'})['query']['userinfo']
                report['loggedOutOwnPreparationSession']='anon' in user or user.get('id')==0
            except Exception as error:report['logoutErrorType']=type(error).__name__
        jar.clear()
        report['passed']=report['passed'] and report['loggedOutOwnPreparationSession']
        (evidence/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    assert report['passed'],'External fixture session cleanup failed'
    return report
