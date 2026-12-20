"""Create only private loopback MediaWiki fixtures through its genuine API."""
import http.cookiejar,json,pathlib,time,urllib.parse,urllib.request
ROOT=pathlib.Path(__file__).resolve().parents[3]
def seed_watch_fixture(label):
    password=(ROOT/'_sources/integration-services/private/mediawiki-admin-password.txt').read_text().strip()
    opener=urllib.request.build_opener(urllib.request.ProxyHandler({}),urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))
    def api(parameters,post=False):
        query=urllib.parse.urlencode({'format':'json','formatversion':'2',**parameters});url='http://127.0.0.1:18765/w/api.php'
        request=urllib.request.Request(url if post else url+'?'+query,data=query.encode() if post else None)
        with opener.open(request,timeout=30) as response:result=json.load(response)
        assert 'error' not in result,str(result.get('error'));return result
    token=api({'action':'query','meta':'tokens','type':'login'})['query']['tokens']['logintoken']
    assert api({'action':'login','lgname':'MigrationAdmin','lgpassword':password,'lgtoken':token},True)['login']['result']=='Success'
    try:
        csrf=api({'action':'query','meta':'tokens'})['query']['tokens']['csrftoken'];title='Migration watch '+label+' '+str(time.time_ns())
        edit=api({'action':'edit','title':title,'text':'Private migration watchlist regression.','summary':'Private watchlist fixture','watchlist':'watch','token':csrf},True)['edit'];assert edit['result']=='Success'
        api({'action':'protect','title':title,'protections':'edit=sysop','expiry':'1 hour','reason':'Private regression protection','token':csrf},True)
        rows=api({'action':'query','list':'watchlist','wllimit':'500','wlallrev':'1','wlprop':'ids|title|flags|comment|parsedcomment|timestamp|sizes|user|loginfo'})['query']['watchlist']
        row=next(item for item in rows if item['title']==title and item.get('logtype')=='protect')
        return {'title':title,'revid':edit['newrevid'],'log':row,'privateServer':True}
    finally:api({'action':'logout','token':csrf},True)
