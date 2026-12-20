"""Create isolated article fixtures through the authorized local MediaWiki API."""
import argparse
import hashlib
import json
import re
import time
import urllib.parse
import urllib.request
from pathlib import Path

ROOT=Path(__file__).resolve().parents[3]


def seed_article(title, canonical=False):
    if canonical:
        contract=ROOT/'benchmark_projects/wikipedia-android/migrations/04_reading_lists/canonical/transitions.json'
        def values(value):
            if isinstance(value,dict):
                for child in value.values():yield from values(child)
            elif isinstance(value,list):
                for child in value:yield from values(child)
            elif isinstance(value,str):yield value
        names={value.split(':',1)[1] for value in values(json.loads(contract.read_text(encoding='utf8')))
               if re.fullmatch(r'(?:en|fr):[A-Za-z0-9_]+',value)}
        assert title in names,'Only an article from the unchanged canonical contract is allowed'
    else:
        assert re.fullmatch(r'Task04Smoke\d+',title)
    private=ROOT/'_sources/integration-services/private'
    username=(private/'mediawiki-batchb-username.txt').read_text(encoding='utf8').strip()
    password=(private/'mediawiki-batchb-password.txt').read_text(encoding='utf8').strip()
    opener=urllib.request.build_opener(urllib.request.ProxyHandler({}),urllib.request.HTTPCookieProcessor())
    def call(params,post=False):
        encoded=urllib.parse.urlencode({'format':'json','formatversion':'2',**params})
        endpoint='http://127.0.0.1:18765/w/api.php'
        request=urllib.request.Request(endpoint if post else endpoint+'?'+encoded,data=encoded.encode() if post else None,headers={'User-Agent':'LTB-Task04-SharedProduct/1.0'})
        with opener.open(request,timeout=45) as response:return json.load(response)
    content='== Saved workflow ==\nShared-client task 04 article fixture '+title+'.'
    if canonical:
        before=call({'action':'query','titles':title,'prop':'revisions','rvprop':'content|ids','rvslots':'main'})['query']['pages'][0]
        if not before.get('missing',False):
            revision=before['revisions'][0]
            assert revision['slots']['main']['content']==content,'Preserving existing non-fixture canonical page'
            return {'title':title,'normalizedTitle':before['title'],'pageId':before['pageid'],
                    'revision':revision['revid'],'contentSha256':hashlib.sha256(content.encode()).hexdigest(),
                    'independentReadback':True,'createdThisInvocation':False,
                    'service':'MediaWiki http://127.0.0.1:18765','clientStateInjected':False}
    token=call({'action':'query','meta':'tokens','type':'login'})['query']['tokens']['logintoken']
    response=call({'action':'clientlogin','username':username,'password':password,'logintoken':token,'loginreturnurl':'http://127.0.0.1:18765/w/'},True)
    assert response.get('clientlogin',{}).get('status')=='PASS','Local fixture login failed'
    csrf=call({'action':'query','meta':'tokens'})['query']['tokens']['csrftoken']
    edit={'action':'edit','title':title,'text':content,'summary':'Shared client Saved regression fixture','token':csrf}
    if canonical:edit['createonly']='1'
    response=call(edit,True)
    captcha=response.get('edit',{}).get('captcha')
    if captcha:
        match=re.fullmatch(r'\s*(\d+)\s*([+\-\u2212])\s*(\d+)\s*=?\s*',captcha.get('question',''))
        assert match,'Unsupported controlled captcha'
        answer=int(match[1])+int(match[3]) if match[2]=='+' else int(match[1])-int(match[3])
        response=call({**edit,'captchaid':captcha['id'],'captchaword':str(answer)},True)
    assert response.get('edit',{}).get('result')=='Success','Local fixture edit failed'
    # Independent unauthenticated session confirms the actual persisted content.
    query=urllib.parse.urlencode({'action':'query','format':'json','formatversion':'2','titles':title,'prop':'revisions','rvprop':'content','rvslots':'main'})
    with urllib.request.build_opener(urllib.request.ProxyHandler({})).open('http://127.0.0.1:18765/w/api.php?'+query,timeout=30) as readback:
        data=json.load(readback)
    pages=data['query']['pages'];body=pages[0]['revisions'][0]['slots']['main']['content']
    assert body==content,'Independent fixture readback differed'
    return {'title':title,'normalizedTitle':pages[0]['title'],'pageId':pages[0]['pageid'],'revision':response['edit']['newrevid'],
            'contentSha256':hashlib.sha256(body.encode()).hexdigest(),'independentReadback':True,
            'createdThisInvocation':True,
            'service':'MediaWiki http://127.0.0.1:18765','clientStateInjected':False}


if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('--output',type=Path,required=True);args=parser.parse_args()
    args.output.parent.mkdir(parents=True,exist_ok=True)
    assert not args.output.exists()
    try:
        result=seed_article('Task04Smoke'+str(int(time.time())))
    except Exception as error:
        failure=args.output.with_name(args.output.stem+'-failure-'+str(int(time.time()))+'.json')
        failure.write_text(json.dumps({'passed':False,'stage':'local-mediawiki-fixture','errorType':type(error).__name__,'error':str(error),'clientStateInjected':False},indent=2),encoding='utf8')
        raise
    args.output.write_text(json.dumps(result,indent=2),encoding='utf8')
    print(json.dumps(result))
