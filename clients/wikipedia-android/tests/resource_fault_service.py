"""Loopback network-only fault boundary over captured real Wikimedia resources.

The article envelope is a controlled fixture. Resource bytes and SHA256 come from
the archived real MathJax capture. This is never vendor/natural-scheduler acceptance.
"""
import argparse
import hashlib
import http.server
import json
import re
import threading
import time
import urllib.parse
from pathlib import Path
from exclusive_http_server import ExclusiveHttpServer, SOURCE_SHA256 as EXCLUSIVE_SOURCE_SHA256

ROOT=Path(__file__).resolve().parents[3]
TITLE='Task04Smoke1797417600'

def main():
    parser=argparse.ArgumentParser();parser.add_argument('--port',type=int,default=0);parser.add_argument('--evidence',type=Path,required=True);args=parser.parse_args()
    reservations=(ROOT/'docs/parallel-runtime-ports-20261216.md').read_text(encoding='utf8')
    reserved={int(port):purpose for port,purpose in re.findall(r'^\| (\d+) \| ([^|]+)\|',reservations,re.M)}
    if args.port in reserved:
        assert 'Wikipedia' in reserved[args.port] and '资源' in reserved[args.port], 'Reserved for another service; choose an unreserved port'
    out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
    source_sha=hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
    capture=ROOT/'audits/wikipedia_full_migration_20261210/mathjax-font-closure-v1'
    resources=json.loads((capture/'report.json').read_text())['resources']
    blobs={}
    for resource in resources:
        path=(capture/resource['file']).resolve();assert path.is_relative_to(capture.resolve())
        data=path.read_bytes();assert hashlib.sha256(data).hexdigest()==resource['sha256']
        blobs[resource['url']]={**resource,'data':data}
    assert len(blobs)==40
    (out/'fixture.json').write_text(json.dumps({'title':TITLE,'networkMockOnly':True,'resources':[dict((key,value) for key,value in row.items() if key!='data') for row in blobs.values()],'constructedArticleEnvelope':True,'realCapturedResourceBytes':True},indent=2),encoding='utf8')
    lock=threading.Lock();failed=False
    def record(row):
        with lock:
            with (out/'requests.jsonl').open('a',encoding='utf8') as stream:stream.write(json.dumps({'at':time.time(),**row})+'\n')
    page={'pageid':127,'ns':0,'title':TITLE,'lastrevid':192,'description':'Controlled offline resource graph'}
    class Handler(http.server.BaseHTTPRequestHandler):
        def log_message(self,*args):pass
        def do_GET(self):
            nonlocal failed
            incoming=urllib.parse.urlsplit(self.path)
            if incoming.path=='/health':
                payload=json.dumps({'networkMockOnly':True,'title':TITLE,'resourceCount':len(blobs),'exclusiveBind':True,'sourceSha256':source_sha,'exclusiveServerSourceSha256':EXCLUSIVE_SOURCE_SHA256}).encode();status=200;mime='application/json';headers={}
            else:
                query=urllib.parse.parse_qs(incoming.query);target=query.get('url',[''])[0]
                if incoming.path!='/fetch' or not target:
                    self.send_error(404);return
                parsed=urllib.parse.urlsplit(target);params=urllib.parse.parse_qs(parsed.query)
                headers={};mime='application/json'
                if target in blobs:
                    row=blobs[target]
                    with lock:
                        fault=row['file']=='latin.js' and not failed
                        if fault:failed=True
                    status=429 if fault else 200;payload=b'Controlled rate limit' if fault else row['data'];mime=row['mime']
                    if fault:headers['Retry-After']='90'
                    record({'kind':'resource','file':row['file'],'status':status,'bytes':len(payload),'sha256':hashlib.sha256(payload).hexdigest()})
                elif parsed.netloc=='en.wikipedia.org' and parsed.path=='/w/api.php' and params.get('action')==['query']:
                    status=200;payload=json.dumps({'batchcomplete':True,'query':{'pages':[page]}}).encode();record({'kind':'article-query','status':status})
                elif parsed.netloc=='en.wikipedia.org' and parsed.path=='/api/rest_v1/page/summary/'+TITLE:
                    status=200;payload=json.dumps({'type':'standard','title':TITLE,'titles':{'canonical':TITLE,'normalized':TITLE,'display':TITLE},'description':page['description'],'extract':'Offline resource graph fixture','revision':'192','pageid':127,'namespace':{'id':0,'text':''},'timestamp':'2026-12-16T00:00:00Z'}).encode();record({'kind':'summary','status':status})
                elif parsed.netloc=='en.wikipedia.org' and parsed.path.startswith('/api/rest_v1/page/mobile-html/'+TITLE):
                    status=200;mime='text/html';payload=('<!doctype html><html lang="en"><head><meta charset="utf-8"><title>'+TITLE+'</title><script src="https://meta.wikimedia.org/api/rest_v1/data/javascript/mobile/mathjax"></script></head><body><h1>'+TITLE+'</h1><p>Controlled mathematical resource fixture.</p><math><mi>A</mi></math></body></html>').encode();record({'kind':'mobile-html','status':status})
                elif parsed.netloc=='en.wikipedia.org' and parsed.path.startswith('/api/rest_v1/page/media-list/'+TITLE):
                    status=200;payload=b'{"items":[]}';record({'kind':'media-list','status':status})
                else:
                    status=404;payload=b'{"title":"Outside controlled fixture"}';record({'kind':'outside-fixture','status':status,'host':parsed.hostname,'path':parsed.path})
            self.send_response(status);self.send_header('Content-Type',mime);self.send_header('Content-Length',str(len(payload)))
            for key,value in headers.items():self.send_header(key,value)
            self.end_headers()
            try:self.wfile.write(payload)
            except (BrokenPipeError,ConnectionError):pass
    server=None
    for _ in range(50):
        selected=ExclusiveHttpServer(('127.0.0.1',args.port),Handler)
        if not args.port and selected.server_address[1] in reserved:
            selected.server_close();continue
        server=selected;break
    assert server is not None,'No unreserved ephemeral listener was available'
    (out/'service.json').write_text(json.dumps({'networkMockOnly':True,'port':server.server_address[1],'resourceCount':len(blobs),'fault':'Exactly first latin.js request returns HTTP429 Retry-After90','queueOrClockInjected':False,'exclusiveBind':True,'sourceSha256':source_sha,'exclusiveServerSourceSha256':EXCLUSIVE_SOURCE_SHA256},indent=2),encoding='utf8')
    server.serve_forever()

if __name__=='__main__':main()
