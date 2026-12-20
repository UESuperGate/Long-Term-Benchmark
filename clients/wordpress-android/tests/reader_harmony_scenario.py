"""External Reader service inputs and actual product UI checks; no product state injection."""
import base64
import hashlib
import json
import struct
import time
import zlib


class ReaderScenarioCompleted(Exception):
    pass


def configure_reader(inputs,private_media=None):
    account = inputs['accounts'][0]
    account['readerPosts'] = {'701:91': {
        'ID': 91, 'site_ID': 701, 'title': 'A &amp;amp; <b>story</b>',
        'content': '<p>Full Reader body from the service.</p><p>\u0645\u0631\u062d\u0628\u0627 \u0628\u0627\u0644\u0642\u0627\u0631\u0626</p><img src="http://127.0.0.1:18788/reader-image.png"><iframe src="http://127.0.0.1:18788/reader-embed"></iframe>',
        'URL': 'https://paid.example/blog/a', 'site_URL': 'https://paid.example/blog/',
        'site_name': 'Fixture Site', 'like_count': 3, 'i_like': False, 'is_following': False,
        'discussion': {'comment_count': 2, 'comments_open': True},
        'meta': {'data': {'site': {'ID': 701, 'name': 'Fixture Site', 'URL': 'https://paid.example/blog/', 'is_private': False}}}
    }}
    account['readerComments'] = {'701:91': [
        {'ID': 1, 'post': {'ID': 91}, 'parent': {'ID': 0}, 'status': 'approved', 'content': '<p>First cached comment</p><script>discard()</script>',
         'date': '2026-12-15T00:00:00Z', 'author': {'name': 'Ann &amp; Bob'}, 'meta': {'data': {'likes': {'found': 1, 'i_like': False}}}},
        {'ID': 2, 'post': {'ID': 91}, 'parent': {'ID': 1}, 'status': 'approved', 'content': '<p>A real nested reply</p>',
         'date': '2026-12-16T00:00:00Z', 'author': {'name': 'Second'}, 'meta': {'data': {'likes': {'found': 0, 'i_like': False}}}}
    ]}
    inputs['readerFailures'] = {'701:91:read': [503], '701:91:comments': [503], '701:91:like': [503], '701:91:comment': [503]}
    def asset(text, kind):
        return {'base64': base64.b64encode(text.encode()).decode(), 'contentType': kind}
    def chunk(kind,value):
        return struct.pack('>I',len(value))+kind+value+struct.pack('>I',zlib.crc32(kind+value)&0xffffffff)
    png=b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',1,1,8,6,0,0,0))+chunk(b'IDAT',zlib.compress(b'\x00\x20\x80\xe0\xff'))+chunk(b'IEND',b'')
    inputs['readerAssets'] = {
        '/reader-mobile.css': asset('body{font-family:sans-serif}img{max-width:100%}', 'text/css'),
        '/reader-embed': asset('<!doctype html><p>Embedded Reader document</p>', 'text/html'),
        '/reader-image.png': {'contentType': 'image/png', 'base64': base64.b64encode(png).decode()}
    }
    if private_media:
        document=account['readerPosts']['701:91']
        document['content']=document['content'].replace('http://127.0.0.1:18788/reader-image.png',private_media['origin']+'/authorized.png')
        document['meta']['data']['site']['is_private']=True


def run_reader(report, service, tap, wait, start, command, bundle, out,private_media=None):
    def decoded_dom(value):
        for _ in range(3):
            if isinstance(value,str):value=json.loads(value)
        return value
    tap('cloud-insights-latest-post-title', 'open-reader-from-real-latest-title')
    wait('cloud-reader-error', 'reader-first-http-failure', "Couldn't load this post. Try again.")
    tap('cloud-reader-retry', 'retry-reader-original-request')
    wait('cloud-reader-title', 'original-reader-title-codec', 'A & story')
    wait('cloud-reader-loaded', 'real-worker-web-document-loaded', 'Article loaded')
    wait('cloud-reader-comments-error', 'independent-comment-request-failure', "Couldn't load comments. Try again.")
    tap('cloud-reader-comments-refresh', 'retry-real-comment-snippet')
    wait('cloud-reader-comments-web', 'native-comments-web')
    tap('cloud-reader-comments-all', 'expand-source-twenty-comment-request')
    wait('cloud-reader-comments-collapse', 'full-comments-route')
    tap('cloud-reader-like', 'failed-like-must-rollback')
    wait('cloud-reader-error', 'like-error', 'Could not update this post. Please try again.')
    wait('cloud-reader-like', 'like-count-rolled-back', 'Like (3)')
    tap('cloud-reader-like', 'explicit-like-retry')
    wait('cloud-reader-like', 'real-like-acknowledged', 'Unlike (4)')
    tap('cloud-reader-follow', 'follow-real-reader-site')
    wait('cloud-reader-follow', 'real-follow-acknowledged', 'Following')
    tap('cloud-reader-comment-input', 'enter-comment', 'A comment sent by the actual Reader UI')
    tap('cloud-reader-comment-send', 'first-comment-write-fails')
    wait('cloud-reader-comments-error', 'comment-write-rollback', 'Could not send your comment. Please try again.')
    tap('cloud-reader-comment-send', 'explicit-comment-write-retry')
    wait('cloud-reader-comments-title', 'real-comment-count-incremented', 'Comments (3)')
    # Read only app-produced DOM evidence; never write app storage/cache/credentials.
    render=command('shell','cat','/data/app/el2/100/base/'+bundle+'/haps/entry/files/reader-render.json')
    (out/'reader-native-render.json').write_text(render,encoding='utf-8')
    dom_path='/data/app/el2/100/base/' + bundle + '/haps/entry/files/reader-dom.json'
    raw_dom=command('shell', 'cat',dom_path)
    (out/'reader-native-dom-raw.json').write_text(raw_dom,encoding='utf-8')
    dom=decoded_dom(raw_dom)
    (out / 'reader-native-dom.json').write_text(json.dumps(dom, ensure_ascii=True, indent=2), encoding='utf-8')
    assert dom['title'] == 'Reader Post' and 'Full Reader body from the service.' in dom['text'], 'Actual Web DOM title/body must match the complete source-rendered Reader document'
    assert dom['dir']=='rtl', 'Real OS ICU mixed-text result must reach the original HTML shell'
    assert dom['iframes'] == 1 and any(row['width'] == 1 and row['height'] == 1 for row in dom['images']), dom
    # Remove only this round's identical, test-only observer output. SQL/body/
    # auth are untouched. Cold DOM evidence must then be newly produced by Web,
    # rather than accidentally reading the persisted warm diagnostic file.
    raw_copy=out/'reader-native-dom-original.bin'
    command('file','recv',dom_path,str(raw_copy))
    assert command('shell','sha256sum',dom_path).split()[0]==hashlib.sha256(raw_copy.read_bytes()).hexdigest()
    command('shell','rm',dom_path)
    assert 'ABSENT' in command('shell','sh','-c','test ! -e '+dom_path+' && echo ABSENT')
    report['ownedWarmDomDiagnosticRemovedForCold']=True
    before = report['service']['issuedTokens']
    service['setReaderFailures']('701:91:read', [503])
    service['setReaderFailures']('701:91:comments', [503])
    start()
    wait('cloud-sites-title', 'reader-cold-authenticated-account')
    tap('cloud-site-stats-701', 'reader-cold-insights')
    wait('cloud-insights-latest-post-title', 'reader-cold-latest-route')
    tap('cloud-insights-latest-post-title', 'reader-cold-open-cached-post')
    wait('cloud-reader-error', 'reader-cold-failed-refresh-preserves-cache', "Couldn't load this post. Try again.")
    wait('cloud-reader-title', 'reader-cold-real-rdb-post', 'A & story')
    wait('cloud-reader-like', 'reader-cold-real-rdb-engagement', 'Unlike (4)')
    wait('cloud-reader-comments-title', 'reader-cold-real-rdb-comment-count', 'Comments (3)')
    wait('cloud-reader-comments-error', 'reader-cold-comment-refresh-failed', "Couldn't load comments. Try again.")
    wait('cloud-reader-comments-web', 'reader-cold-real-rdb-comments')
    wait('cloud-reader-loaded','reader-cold-real-web-document','Article loaded')
    deadline=time.monotonic()+8;cold_dom=None
    while time.monotonic()<deadline:
        exists=command('shell','sh','-c','test -f '+dom_path+' && echo PRESENT || echo ABSENT')
        if 'PRESENT' not in exists:time.sleep(.1);continue
        cold_raw=command('shell','cat',dom_path)
        try:cold_dom=decoded_dom(cold_raw)
        except (ValueError,TypeError):time.sleep(.1);continue
        break
    assert isinstance(cold_dom,dict),'Cold Web did not produce fresh DOM evidence'
    (out/'reader-cold-dom-raw.json').write_text(cold_raw,encoding='utf-8')
    (out/'reader-cold-dom.json').write_text(json.dumps(cold_dom,ensure_ascii=True,indent=2),encoding='utf-8')
    assert 'Full Reader body from the service.' in cold_dom['text'] and cold_dom['dir']=='rtl'
    assert cold_dom['iframes']==1 and any(row['complete'] and row['width']==1 for row in cold_dom['images'])
    report['coldWebDomIndependentlyCaptured']=True
    assert report['service']['issuedTokens'] == before
    requests = report['service']['readerRequests']
    assert any(row.get('apiVersion') == '1.2' and row['status'] == 503 for row in requests)
    assert any(row['action'] == 'comments' and row.get('number') == 1 and row['status'] == 200 for row in requests)
    assert any(row['action'] == 'comments' and row.get('number') == 20 and row['status'] == 200 for row in requests)
    writes = [(row['action'], row['status']) for row in requests if row['method'] == 'POST']
    assert writes == [('like', 503), ('like', 200), ('follow', 200), ('comment', 503), ('comment', 200)], writes
    if private_media:
        service['setReaderContent'](7101,'701:91','<p>Private image cancellation</p><img src="'+private_media['origin']+'/slow.png">')
        tap('cloud-reader-refresh','request-real-private-slow-image')
        deadline=time.monotonic()+15
        while not any(row['path']=='/slow.png' for row in private_media['evidence']['requests']) and time.monotonic()<deadline:time.sleep(.1)
        assert any(row['path']=='/slow.png' and row['bearerValid'] for row in private_media['evidence']['requests']), 'Private RCP request was not dispatched'
        tap('cloud-reader-back','cancel-inflight-private-image-on-real-back')
        deadline=time.monotonic()+8
        while not any(row['path']=='/slow.png' and row.get('peerClosedBeforeBody') for row in private_media['evidence']['requests']) and time.monotonic()<deadline:time.sleep(.1)
        slow=[row for row in private_media['evidence']['requests'] if row['path']=='/slow.png']
        assert len(slow)==1 and slow[0].get('peerClosedBeforeBody'), 'Back must close actual TLS request without retry'
        assert any(row['path']=='/authorized.png' and row['bearerValid'] and row['bytesSent']>0 for row in private_media['evidence']['requests'])
        report['readerPrivateBearerTlsUiPassed']=True
        report['readerPrivateCancellationUiPassed']=True
        report['readerPrivateCookieUiPassed']=False
    else:tap('cloud-reader-back', 'reader-back-to-statistics')
    tap('cloud-insights-refresh', 'source-refresh-after-real-reader-writes')
    wait('cloud-insights-latest-engagement', 'latest-reflects-server-reader-writes', 'Likes: 4 \u00b7 Comments: 3')
    tap('cloud-insights-my-sites', 'reader-back-to-sites')
    tap('cloud-sign-out', 'reader-explicit-sign-out')
    wait('cloud-login-title', 'reader-logout')
    start()
    wait('cloud-account-entry', 'reader-cold-logged-out')
    tap('cloud-account-entry', 'reader-cold-no-session')
    wait('cloud-login-title', 'reader-cold-session-absent')
    report['readerProductionUiPassed'] = True
    report['readerScope'] = 'Latest route, original parser worker, real Web/CSS/image/iframe, OS relational post/comment cache, explicit retry/like/follow/comment and cold failed-refresh persistence. Public media only; rich comment-span parity/full Reader feeds/private image TLS/four-role parity remain open.'
    if private_media:
        report['readerScope']='Latest route/original parser worker/Web, actual private PNG over verified per-session TLS/CONNECT with the real issued OAuth bearer, Back closes in-flight TLS without cookie fallback, post/comment writes and cold relational cache/Stats refresh/logout. Cookie-based private Web fallback, rich span/full feed/media transforms/Vanilla/four-role parity remain open.'
    raise ReaderScenarioCompleted()
