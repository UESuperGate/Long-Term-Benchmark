"""Independent read-only observation of the real private MediaWiki contributor."""
import json,urllib.parse,urllib.request
def contributor_snapshot():
    params={'action':'query','format':'json','formatversion':'2','list':'users','ususers':'MigrationAdmin','usprop':'editcount|registration','meta':'allmessages','ammessages':'project-localized-name-enwiki'}
    opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
    with opener.open('http://127.0.0.1:18765/w/api.php?'+urllib.parse.urlencode(params),timeout=30) as response:data=json.load(response)
    user=data['query']['users'][0];assert isinstance(user['editcount'],int)
    return {'name':user['name'],'edits':user['editcount'],'registration':user.get('registration') or '', 'project':data['query']['allmessages'][0].get('content') or 'enwiki'}
