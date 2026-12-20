"""Exercise the explicit Reader feed extension over actual local HTTP."""
import argparse,hashlib,json,socket,urllib.error,urllib.parse,urllib.request
from pathlib import Path
from cloud_account_fixture import cloud_account_fixture
from cloud_account_harmony import scenario
from reader_feed_fixture import configure_reader_feed

parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--evidence',type=Path,required=True);args=parser.parse_args()
out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
report={'passed':False,'hostOnly':True,'nativeUiPassed':False,'checks':[],'service':{}}
inputs=scenario();configure_reader_feed(inputs);opener=urllib.request.build_opener(urllib.request.ProxyHandler({}));token=None;port=None
try:
    with cloud_account_fixture(inputs,report['service']) as service:
        port=urllib.parse.urlsplit(service['origin']).port
        def request(path,method='GET',body=None,bearer=None):
            headers={'Authorization':'Bearer '+bearer} if bearer else {}
            if body is not None:headers['Content-Type']='application/x-www-form-urlencoded'
            raw=urllib.parse.urlencode(body).encode() if isinstance(body,dict) else body
            req=urllib.request.Request(service['origin']+path,data=raw,headers=headers,method=method)
            try:
                with opener.open(req,timeout=5) as response:return response.status,json.load(response)
            except urllib.error.HTTPError as response:return response.code,json.load(response)
        status,menu=request('/rest/v1.3/read/menu?locale=zh_CN');assert status==200 and len(menu['default'])==3;report['checks'].append('real guest v1.3 localized menu with stored endpoints')
        path='/rest/v1.2/read/following?number=20&order=DESC&meta=site,likes'
        status,feed=request(path);assert status==200 and [p['ID'] for p in feed['posts']]==[91,92,93]
        dates=[p['date'] for p in feed['posts']];assert dates==sorted(dates,reverse=True);report['checks'].append('exact20/DESC/meta feed and independent newest-first payload')
        status,post=request('/rest/v1.1/read/sites/701/posts/91/?meta=site,likes');assert status==200 and '<iframe' in post['content'];report['checks'].append('full actual guest post read without credentials')
        comments='/rest/v1.1/sites/701/posts/91/replies/?number=1&meta=likes&force=wpcom&hierarchical=true&order=ASC&page=1'
        assert request(comments)[0]==200;assert request(comments.replace('number=1','number=2'))[0]==400;report['checks'].append('source guest comment query, independent invalid shape rejection')
        assert request(path,bearer='invalid-round-token')[0]==401;report['checks'].append('supplied invalid bearer cannot silently fall back to guest')
        service['setReaderFeed'](stage='gap');status,feed=request(path);assert [p['ID'] for p in feed['posts']]==[101,102,103]
        before=urllib.parse.quote(feed['posts'][1]['date'],safe='');status,older=request(path+'&before='+before);assert status==200 and [p['ID'] for p in older['posts']]==[103,104,105];report['checks'].append('external source transition and actual before-date gap-fill HTTP')
        service['setReaderFeed'](stage='empty');assert request(path)[1]['posts']==[]
        service['setReaderFeed'](stage='initial',failures=[503]);assert request(path)[0]==503;assert request(path)[0]==200;report['checks'].append('real empty response, independent503 and explicit next-read success')
        status,result=request('/oauth2/token','POST',{'grant_type':'password','client_id':inputs['clientId'],'client_secret':inputs['clientSecret'],'username':'fixture-owner','password':'fixture-password','get_bearer_token':'true','wpcom_otp':'123456'})
        assert status==200;token=result['access_token'];assert service['isActiveToken'](token)
        assert request('/rest/v1.1/me',bearer=token)[1]['ID']==7101;report['checks'].append('real issued token and account binding, token values never in report')
        assert request('/rest/v1.3/read/feed/88/posts/959/?meta=site,likes',bearer=token)[1]['feed_item_ID']==959
        assert request('/rest/v1.2/read/sites/0/posts/959/?meta=site,likes',bearer=token)[1]['is_external'] is True
        assert request('/rest/v1.1/read/feed/88',bearer=token)[1]['feed_URL']=='https://rss.example/feed.xml';report['checks'].append('actual source RSSv1.3 cold/v1.2 cached/site0 andv1.1 feed metadata')
        url=urllib.parse.quote('https://rss.example/feed.xml',safe='')
        assert request('/rest/v1.1/read/following/mine/new?source=android&url='+url,'POST',b'',token)[1]['subscribed'] is True
        assert request('/rest/v1.1/read/following/mine/delete?url='+url,'POST',b'',token)[1]['subscribed'] is False;report['checks'].append('source URL-based RSS follow/unfollow real authenticated POST')
        assert not any(r['authorizationSupplied'] for r in report['service']['readerFeedRequests'] if not r['authenticated'] and r['status']==200)
        report['passed']=True
except BaseException as error:report['error']=repr(error)
finally:
    token=None
    report['listenerAbsenceVerified']=False
    if port:
        with socket.socket() as probe:report['listenerAbsenceVerified']=probe.connect_ex(('127.0.0.1',port))!=0
    report['passed']=report['passed'] and report['listenerAbsenceVerified'] and report['service'].get('serverStopped',False) and report['service'].get('activeTokensAfterCleanup')==0
    report['sourceHashes']={}
    for name in ('reader_feed_fixture_check.py','reader_feed_fixture.py','cloud_account_fixture.py','reader_harmony_scenario.py'):
        p=Path(__file__).with_name(name);raw=p.read_bytes();(out/name).write_bytes(raw);report['sourceHashes'][name]=hashlib.sha256(raw).hexdigest()
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
print(json.dumps({'passed':report['passed'],'checks':len(report['checks']),'listenerAbsenceVerified':report['listenerAbsenceVerified'],'error':report.get('error')}))
raise SystemExit(0 if report['passed'] else 1)
