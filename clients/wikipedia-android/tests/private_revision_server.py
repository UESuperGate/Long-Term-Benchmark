"""Independent server observations for private native revision regressions."""
import http.cookiejar
import json
import pathlib
import urllib.parse
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[3]

def observe_revision(title, author, seed_discussion=False):
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}), urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))
    def api(parameters, post=False):
        query = urllib.parse.urlencode({'format':'json', 'formatversion':'2', **parameters})
        url = 'http://127.0.0.1:18765/w/api.php'
        with opener.open(urllib.request.Request(url if post else url+'?'+query, data=query.encode() if post else None), timeout=30) as response:
            result = json.load(response)
        if 'error' in result: raise RuntimeError(result['error']['code'])
        return result
    password = (ROOT/'_sources/integration-services/private/mediawiki-admin-password.txt').read_text().strip()
    token = api({'action':'query', 'meta':'tokens', 'type':'login'})['query']['tokens']['logintoken']
    assert api({'action':'login', 'lgname':'MigrationAdmin', 'lgpassword':password, 'lgtoken':token}, True)['login']['result']=='Success'
    csrf = api({'action':'query', 'meta':'tokens'})['query']['tokens']['csrftoken']
    try:
        if seed_discussion:
            assert author.startswith('MigrationUser') and author.removeprefix('MigrationUser').isdigit(), 'Only isolated revision fixture accounts may be seeded'
            api({'action':'edit', 'title':'User talk:'+author, 'text':'== Native navigation regression ==\nPrivate fixture discussion. ~~~~', 'summary':'Seed private navigation regression', 'token':csrf}, True)
        page = api({'action':'query', 'prop':'revisions', 'titles':title, 'rvprop':'ids|user|content|comment', 'rvslots':'main'})['query']['pages'][0]
        logs = api({'action':'query', 'list':'logevents', 'letype':'thanks', 'leuser':'MigrationAdmin', 'letitle':'User:'+author, 'lelimit':'50'})['query']['logevents']
        revision = page['revisions'][0]
        return {'revision':revision['revid'], 'author':revision['user'], 'text':revision['slots']['main']['content'], 'summary':revision['comment'], 'thanksLogCount':len(logs)}
    finally:
        api({'action':'logout', 'token':csrf}, True)
