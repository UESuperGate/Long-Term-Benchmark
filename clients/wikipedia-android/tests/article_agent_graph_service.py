"""Explicit network fixture: captured MathJax plus valid late CSS/image edges.

Only HTTP bytes/delays are controlled. No client state, timers, SDK callbacks or
WorkScheduler events are provided by this service.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import threading
import time
import urllib.parse
from http.server import BaseHTTPRequestHandler
from exclusive_http_server import ExclusiveHttpServer,SOURCE_SHA256

ROOT=Path(__file__).resolve().parents[3]
TITLE='Task04AgentGraph20261217'
SHARED_TITLE=TITLE+'Shared'
MATH='https://meta.wikimedia.org/api/rest_v1/data/javascript/mobile/mathjax'
CSS='https://en.wikipedia.org/w/resources/article-agent.css'
NESTED='https://en.wikipedia.org/w/resources/article-agent-nested.css'
IMAGE='https://en.wikipedia.org/static/images/article-agent-fixture.png'
JPEG='https://en.wikipedia.org/static/images/article-agent-fixture.jpg'

def main():
    parser=argparse.ArgumentParser();parser.add_argument('--evidence',type=Path,required=True);parser.add_argument('--port',type=int,default=0);parser.add_argument('--render-probe',action='store_true');parser.add_argument('--jpeg-render-probe',action='store_true');parser.add_argument('--controlled-429-user-retry',action='store_true');args=parser.parse_args()
    assert not args.jpeg_render_probe or args.render_probe
    out=args.evidence.resolve();assert out.is_relative_to(ROOT/'audits');out.mkdir(exist_ok=False)
    source_sha=hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
    captured=ROOT/'audits/wikipedia_full_migration_20261210/mathjax-font-closure-v1'
    rows=json.loads((captured/'report.json').read_text())['resources'];blobs={}
    for row in rows:
        path=(captured/row['file']).resolve();assert path.is_relative_to(captured.resolve())
        data=path.read_bytes();assert hashlib.sha256(data).hexdigest()==row['sha256']
        blobs[row['url']]={'data':data,'mime':row['mime'],'kind':'captured-mathjax','source':str(path.relative_to(ROOT))}
    assert len(blobs)==40 and MATH in blobs
    image_source=ROOT/'clients/wikipedia-android/harmony/entry/src/main/resources/base/media/wikipedia_launcher.png'
    blobs[CSS]={'data':('@import url("'+NESTED+'");.offlineAgent{color:#123456}').encode(),'mime':'text/css','kind':'constructed-css'}
    blobs[NESTED]={'data':('.offlineAgent{background-image:url("'+IMAGE+'");background-size:24px 24px}').encode(),'mime':'text/css','kind':'constructed-nested-css'}
    blobs[IMAGE]={'data':image_source.read_bytes(),'mime':'image/png','kind':'real-image-asset','source':str(image_source.relative_to(ROOT))}
    jpeg_dimensions=None
    if args.jpeg_render_probe:
        jpeg_capture=ROOT/'audits/wikipedia_full_migration_20261210/android-image-share-v3'
        captured_report=json.loads((jpeg_capture/'report.json').read_text(encoding='utf8'));assert captured_report['passed'] and captured_report['platform']=='android'
        jpeg=jpeg_capture/'shared-image.jpg';jpeg_data=jpeg.read_bytes();captured_image=captured_report['sharedImage']
        assert hashlib.sha256(jpeg_data).hexdigest()==captured_image['sha256'] and len(jpeg_data)==captured_image['bytes'] and captured_image['format']=='JPEG'
        jpeg_dimensions=captured_image['dimensions'];assert jpeg_dimensions==[1280,1657]
        blobs[JPEG]={'data':jpeg_data,'mime':'image/jpeg','kind':'captured-original-android-shared-public-image','source':str(jpeg.relative_to(ROOT))}
    initial_roots=([CSS,MATH,IMAGE]+([JPEG] if args.jpeg_render_probe else [])) if args.render_probe else [CSS,MATH]
    fixture={'title':TITLE,'sharedTitle':SHARED_TITLE,'networkMockOnly':True,'constructedArticleEnvelope':True,'queueClockOrCallbackInjected':False,
        'initialRoots':initial_roots,'renderProbe':args.render_probe,'jpegRenderProbe':args.jpeg_render_probe,'controlled429UserRetry':args.controlled_429_user_retry,'controlled429Url':NESTED if args.controlled_429_user_retry else None,'jpegDimensions':jpeg_dimensions,'resourceCount':len(blobs),'resources':[{'url':url,'sha256':hashlib.sha256(row['data']).hexdigest(),
        'bytes':len(row['data']),'mime':row['mime'],'kind':row['kind'],'source':row.get('source')} for url,row in blobs.items()]}
    (out/'fixture.json').write_text(json.dumps(fixture,indent=2),encoding='utf8')
    lock=threading.Lock()
    def record(row):
        with lock:
            with (out/'requests.jsonl').open('a',encoding='utf8') as stream:stream.write(json.dumps({'at':time.time(),'monotonic':time.monotonic(),**row})+'\n')
    def gate(name):
        deadline=time.monotonic()+180
        while time.monotonic()<deadline:
            marker=out/name
            if marker.exists():
                try:return bool(json.loads(marker.read_text()).get('releaseNetworkBytes'))
                except (OSError,ValueError):pass
            time.sleep(.05)
        return False
    pages=[{'pageid':127+n,'ns':0,'title':title,'lastrevid':192+n,'description':'Controlled complete offline graph','displaytitle':title}
           for n,title in enumerate([TITLE,SHARED_TITLE])]
    class Handler(BaseHTTPRequestHandler):
        def log_message(self,*args):pass
        def do_GET(self):
            incoming=urllib.parse.urlsplit(self.path)
            if incoming.path=='/health':
                self.reply(200,json.dumps({'sourceSha256':source_sha,'exclusiveServerSourceSha256':SOURCE_SHA256,
                    'networkMockOnly':True,'resourceCount':len(blobs),'initialRootCount':len(initial_roots),'exclusiveBind':True}).encode(),'application/json');return
            values=urllib.parse.parse_qs(incoming.query);target=values.get('url',[''])[0]
            if incoming.path!='/fetch' or not target:self.reply(404,b'Outside fixture','text/plain');return
            parsed=urllib.parse.urlsplit(target);params=urllib.parse.parse_qs(parsed.query)
            if target in blobs:
                row=blobs[target];record({'phase':'requested','kind':row['kind'],'url':target})
                if args.controlled_429_user_retry and target==NESTED and not (out/'429-resource-restored.json').exists():
                    record({'phase':'controlled-resource-429','kind':row['kind'],'url':target,'status':429})
                    self.reply(429,b'Controlled local resource temporarily rate limited','text/plain');return
                if (out/'deny-resources.json').exists():
                    record({'phase':'resource-denied','kind':row['kind'],'url':target,'status':503})
                    self.reply(503,b'Resources unavailable in the cold-cache phase','text/plain');return
                if target==CSS:
                    if not gate('home-confirmed.json') or not gate('css-release.json'):
                        self.reply(503,b'Network fixture gate was not released','text/plain');return
                data=row['data'];record({'phase':'response-start','kind':row['kind'],'url':target,'status':200,
                    'sha256':hashlib.sha256(data).hexdigest(),'bytes':len(data)})
                self.reply(200,data,row['mime']);return
            selected=next((page for page in pages if params.get('titles')==[page['title']]),None)
            rest_path=parsed.path.split('/')
            rest_kind=rest_path[4] if len(rest_path)>=6 and rest_path[:4]==['','api','rest_v1','page'] else ''
            valid_rest=rest_kind in ['summary','mobile-html','media-list'] and (len(rest_path)==6 or rest_kind=='media-list' and len(rest_path)==7 and rest_path[6].isdigit())
            rest_page=next((page for page in pages if valid_rest and urllib.parse.unquote(rest_path[5])==page['title']),None)
            article_api=parsed.path=='/w/api.php' and selected is not None
            article_rest=rest_page is not None
            if (out/'deny-resources.json').exists() and parsed.netloc=='en.wikipedia.org' and (article_api or article_rest):
                record({'phase':'article-network-denied','kind':'article-api' if article_api else 'article-rest','status':503})
                self.reply(503,b'{"error":{"code":"offline-fixture-network-unavailable"}}','application/json');return
            if parsed.netloc=='en.wikipedia.org' and parsed.path=='/w/api.php' and params.get('action')==['query']:
                if params.get('meta')==['userinfo']:
                    payload={'query':{'userinfo':{'id':0,'anon':True,'name':'127.0.0.1'}}}
                elif selected and 'info' in params.get('prop',[''])[0].split('|') and not params.get('generator'):
                    record({'phase':'metadata-waiting-for-home','kind':'metadata','status':None})
                    if not gate('home-confirmed.json'):
                        self.reply(503,b'Metadata gate was not released','text/plain');return
                    payload={'batchcomplete':True,'query':{'pages':[selected]}}
                    record({'phase':'response-start','kind':'metadata','status':200})
                else:
                    query=(params.get('gpssearch') or params.get('gsrsearch') or [''])[0]
                    matches=[page for page in pages if query.lower().replace(' ','_') in page['title'].lower()] if query else ([selected] if selected else [])
                    payload={'batchcomplete':True,'query':{'pages':matches}}
                self.reply(200,json.dumps(payload).encode(),'application/json');return
            prefix='/api/rest_v1/page/'
            if parsed.netloc=='en.wikipedia.org' and rest_page and parsed.path==prefix+'summary/'+rest_page['title']:
                title=rest_page['title']
                payload={'type':'standard','title':title,'titles':{'canonical':title,'normalized':title,'display':title},
                    'description':rest_page['description'],'extract':'A real parser and system transfer fixture','revision':str(rest_page['lastrevid']),
                    'pageid':rest_page['pageid'],'namespace':{'id':0,'text':''},'timestamp':'2026-12-17T00:00:00Z'}
                self.reply(200,json.dumps(payload).encode(),'application/json');return
            if parsed.netloc=='en.wikipedia.org' and rest_page and parsed.path==prefix+'mobile-html/'+rest_page['title']:
                title=rest_page['title']
                data=('<!doctype html><html lang="en" about="https://en.wikipedia.org/wiki/Special:Redirect/revision/'+str(rest_page['lastrevid'])+'"><head><meta charset="utf-8">'
                    '<meta property="mw:pageId" content="'+str(rest_page['pageid'])+'"><title>'+title+'</title>'
                    '<link rel="stylesheet" href="'+CSS+'"><script src="'+MATH+'"></script></head><body>'
                    '<h1>'+title+'</h1><p class="offlineAgent">Complete offline graph fixture.</p>'+
                    ('<img id="offline-agent-image" src="'+IMAGE+'" width="96" height="96"><math display="block"><mfrac><mi>a</mi><mi>b</mi></mfrac></math>' if args.render_probe else '<math><mi>A</mi></math>')+
                    ('<img id="offline-agent-jpeg" src="'+JPEG+'" width="128" height="166">' if args.jpeg_render_probe else '')+
                    '</body></html>').encode()
                record({'phase':'response-start','kind':'mobile-html','status':200,'sha256':hashlib.sha256(data).hexdigest()})
                self.reply(200,data,'text/html');return
            if parsed.netloc=='en.wikipedia.org' and rest_page and rest_kind=='media-list':
                self.reply(200,b'{"items":[]}','application/json');return
            record({'phase':'outside-fixture','host':parsed.hostname,'path':parsed.path,'status':404})
            self.reply(404,b'{"title":"Outside controlled graph fixture"}','application/json')
        def reply(self,status,payload,mime):
            self.send_response(status);self.send_header('Content-Type',mime);self.send_header('Content-Length',str(len(payload)));self.end_headers()
            try:self.wfile.write(payload);self.wfile.flush()
            except (BrokenPipeError,ConnectionError):pass
    catalog=(ROOT/'docs/parallel-runtime-ports-20261216.md').read_text(encoding='utf8')
    reserved={int(value) for value in re.findall(r'\b\d{4,5}\b',catalog)}
    assert not args.port or args.port not in reserved,'Preserving reserved fixed ports; use an exclusive dynamic host listener'
    server=None
    for _ in range(50):
        candidate=ExclusiveHttpServer(('127.0.0.1',args.port),Handler)
        if candidate.server_address[1] in reserved:candidate.server_close();continue
        server=candidate;break
    assert server is not None
    (out/'service.json').write_text(json.dumps({'port':server.server_address[1],'networkMockOnly':True,'componentOnly':False,
        'sourceSha256':source_sha,'exclusiveServerSourceSha256':SOURCE_SHA256,'exclusiveBind':True,'resourceCount':len(blobs),
        'metadataAfterHome':True,'cssAfterExplicitNetworkRelease':True,'queueClockOrCallbackInjected':False},indent=2),encoding='utf8')
    server.serve_forever()

if __name__=='__main__':main()
