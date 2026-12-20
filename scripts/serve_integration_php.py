"""Loopback CGI host for real local vendor applications; no mock API responses.

Separate PHP-CGI processes let MediaWiki make concurrent REST requests on Windows.
All application logic, authentication and database work stays in vendor PHP code.

Also exposes a minimal Wikipedia RESTBase-compatible facade under /api/rest_v1 so
pinned Android readers can load private MediaWiki fixtures. Summary/HTML content is
produced from real MediaWiki action=query/action=parse output (not canned pages).
"""
from __future__ import annotations
import argparse, datetime, html, http.server, json, mimetypes, os, pathlib, re, subprocess, time, urllib.parse, urllib.request

def main():
    p=argparse.ArgumentParser();p.add_argument('--root',type=pathlib.Path,required=True);p.add_argument('--php',type=pathlib.Path,required=True);p.add_argument('--port',type=int,required=True);p.add_argument('--prefix',default='/w');p.add_argument('--php-opcache-dir',type=pathlib.Path);args=p.parse_args()
    root=args.root.resolve();php=args.php.resolve()
    php_command=[str(php),'-c',str(php.parent/'php.ini')]
    if args.php_opcache_dir:
        cache=args.php_opcache_dir.resolve();cache.mkdir(parents=True,exist_ok=True)
        extension=php.parent/'ext/php_opcache.dll'
        if not extension.is_file():raise RuntimeError('Requested PHP OPcache extension is unavailable')
        php_command += ['-d','zend_extension='+str(extension),'-d','opcache.enable=1','-d','opcache.file_cache_only=1','-d','opcache.file_cache='+cache.as_posix(),'-d','opcache.validate_timestamps=1','-d','opcache.revalidate_freq=0','-d','opcache.file_cache_consistency_checks=1']
    api_origin=f'http://127.0.0.1:{args.port}{args.prefix}/api.php'

    def mediawiki_api(parameters):
        query=urllib.parse.urlencode({'format':'json','formatversion':'2',**parameters})
        request=urllib.request.Request(api_origin+'?'+query,headers={'User-Agent':'LTB-local-REST-facade/1.0'})
        with urllib.request.urlopen(request,timeout=60) as response:
            return json.load(response)

    def short_description(text):
        match=re.search(r'\{\{[Ss]hort description\|(?:1=)?([^}|]+)',text or '')
        return match.group(1).strip() if match else ''

    def page_bundle(title):
        info=mediawiki_api({'action':'query','titles':title,'prop':'info|revisions|pageimages','rvslots':'main','rvprop':'content|timestamp|ids','rvsection':'0','piprop':'thumbnail','pithumbsize':'640','redirects':'','converttitles':''})
        page=(info.get('query') or {}).get('pages') or []
        if not page or page[0].get('missing'):
            return None
        first=page[0]
        lead=((first.get('revisions') or [{}])[0].get('slots') or {}).get('main',{}).get('content') or ''
        description=short_description(lead) or first.get('description') or ''
        parsed=mediawiki_api({'action':'parse','page':first['title'],'prop':'text|displaytitle|revid|sections','disableeditsection':''})
        parse=parsed.get('parse') or {}
        return {
            'title':first['title'],
            'pageId':first.get('pageid') or 0,
            'revision':(first.get('revisions') or [{}])[0].get('revid') or parse.get('revid') or 0,
            'timestamp':(first.get('revisions') or [{}])[0].get('timestamp') or '',
            'namespace':first.get('ns') or 0,
            'description':description,
            'thumbnail':(first.get('thumbnail') or {}).get('source'),
            'html':parse.get('text') or '',
            'displayTitle':re.sub(r'<[^>]+>','',parse.get('displaytitle') or first['title']),
        }

    def rest_summary(title):
        bundle=page_bundle(title)
        if bundle is None:
            return 404, b'{"type":"https://mediawiki.org/wiki/HyperSwitch/errors/not_found","title":"Not found"}','application/json'
        payload={
            'type':'standard',
            'lang':'en',
            'titles':{'canonical':bundle['title'].replace(' ','_'),'normalized':bundle['title'],'display':bundle['displayTitle']},
            'description':bundle['description'],
            'description_source':'local' if bundle['description'] else '',
            'extract':re.sub(r'<[^>]+>',' ',bundle['html'])[:400].strip(),
            'extract_html':bundle['html'][:800],
            'pageid':bundle['pageId'],
            'revision':bundle['revision'],
            'timestamp':bundle['timestamp'],
            'namespace':{'id':bundle['namespace'],'text':''},
        }
        if bundle['thumbnail']:
            payload['thumbnail']={'source':bundle['thumbnail'],'width':640,'height':360}
        body=json.dumps(payload,ensure_ascii=False).encode('utf8')
        return 200, body, 'application/json; charset=utf-8'

    def rest_mobile_html(title):
        bundle=page_bundle(title)
        if bundle is None:
            return 404, b'Not found','text/plain'
        description=html.escape(bundle['description'] or '')
        display=html.escape(bundle['displayTitle'])
        # No PCS global on purpose: Android treats that as mobile-web and still finishes load.
        # Expose a real bridge action so DescriptionEditActivity can be opened from the reader.
        document=f'''<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8"/>
<meta property="mw:pageId" content="{bundle['pageId']}"/>
<meta property="mw:revision" content="{bundle['revision']}"/>
<title>{display}</title>
<style>
body{{font-family:sans-serif;margin:16px;padding-bottom:96px;background:#fff;color:#000}}
h1{{font-size:28px;margin:8px 0}}
#pcs-edit-section-title-description,#title_description_edit{{display:inline-block;margin:8px 0 16px;padding:10px 14px;background:#36c;color:#fff;border-radius:4px;text-decoration:none}}
.description{{color:#54595d;margin-bottom:12px}}
</style>
</head>
<body>
<h1 id="section_0">{display}</h1>
<p class="description" id="pcs-edit-section-title-description-text">{description}</p>
<a id="pcs-edit-section-title-description" href="#edit-description">Edit article description</a>
<a id="title_description_edit" href="#edit-description" style="display:none">Add article description</a>
<div id="content">{bundle['html']}</div>
<script>
function sendBridge(action, data) {{
  try {{
    if (window.pcsClient && pcsClient.onReceiveMessage) {{
      pcsClient.onReceiveMessage(JSON.stringify({{action: action, data: data || {{}}}}));
    }}
  }} catch (e) {{}}
}}
document.getElementById('pcs-edit-section-title-description').addEventListener('click', function(ev) {{
  ev.preventDefault();
  sendBridge('add_title_description', {{}});
}});
document.getElementById('title_description_edit').addEventListener('click', function(ev) {{
  ev.preventDefault();
  sendBridge('add_title_description', {{}});
}});
</script>
</body>
</html>'''
        return 200, document.encode('utf8'), 'text/html; charset=utf-8; profile="https://www.mediawiki.org/wiki/Specs/Mobile-HTML/1.2.1"'

    def rest_transform_wikitext(title, request_body):
        # Android EditPreviewFragment POSTs {"wikitext":"..."} to transform/wikitext/to/mobile-html/{title}.
        try:
            payload=json.loads(request_body.decode('utf8') or '{}')
        except Exception:
            payload={}
        wikitext=payload.get('wikitext') or ''
        parsed=mediawiki_api({'action':'parse','text':wikitext,'contentmodel':'wikitext','prop':'text','disableeditsection':'','title':title.replace('_',' ')})
        parse=parsed.get('parse') or {}
        html_body=parse.get('text') or '<p></p>'
        display=html.escape(title.replace('_',' '))
        document=f'''<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"/><title>{display}</title>
<style>body{{font-family:sans-serif;margin:16px;background:#fff;color:#000}}</style>
</head><body><h1>{display}</h1><div id="content">{html_body}</div></body></html>'''
        return 200, document.encode('utf8'), 'text/html; charset=utf-8; profile="https://www.mediawiki.org/wiki/Specs/Mobile-HTML/1.2.1"'

    def handle_rest(path, method='GET', request_body=b''):
        # /api/rest_v1/<endpoint...>
        relative=path[len('/api/rest_v1/'):]
        parts=[urllib.parse.unquote(part) for part in relative.split('/') if part]
        if len(parts)>=2 and parts[0]=='page' and parts[1]=='summary':
            title=' '.join(parts[2:]).replace('_',' ')
            return rest_summary(title)
        if len(parts)>=2 and parts[0]=='page' and parts[1]=='mobile-html':
            # optional trailing revision id
            title_parts=parts[2:]
            if title_parts and title_parts[-1].isdigit() and len(title_parts)>1:
                title_parts=title_parts[:-1]
            title=' '.join(title_parts).replace('_',' ')
            return rest_mobile_html(title)
        if len(parts)>=2 and parts[0]=='page' and parts[1]=='media-list':
            return 200, b'{"items":[]}','application/json; charset=utf-8'
        if len(parts)>=4 and parts[0]=='transform' and parts[1]=='wikitext' and parts[2]=='to' and parts[3]=='mobile-html':
            title=' '.join(parts[4:]).replace('_',' ') or 'Preview'
            return rest_transform_wikitext(title, request_body)
        if parts and parts[0]=='data':
            # Android may request PCS assets; empty CSS/JS keeps reader offline-local.
            body=b'' if parts[-1].endswith('.css') or 'css' in parts else b''
            content='text/css' if 'css' in parts else 'application/javascript'
            return 200, body, content
        return 404, b'{"title":"Not found"}','application/json'

    class Handler(http.server.BaseHTTPRequestHandler):
        def log_message(self,format,*values):
            # Do not log queries or form contents (authentication may be present).
            elapsed=round(time.monotonic()-getattr(self,'request_started',time.monotonic()),3)
            print(datetime.datetime.now(datetime.timezone.utc).isoformat(),self.command,urllib.parse.urlsplit(self.path).path,'seconds='+str(elapsed),getattr(self,'safe_operation',''),flush=True)
        def do_HEAD(self):self.respond()
        def do_GET(self):self.respond()
        def do_POST(self):self.respond()
        # WordPress REST mutations use PUT/PATCH/DELETE; keep them on the same CGI path.
        def do_PUT(self):self.respond()
        def do_PATCH(self):self.respond()
        def do_DELETE(self):self.respond()
        def respond(self):
            self.request_started=time.monotonic()
            url=urllib.parse.urlsplit(self.path);path=urllib.parse.unquote(url.path)
            size=int(self.headers.get('Content-Length','0'))
            if size<0 or size>40*1024*1024:self.send_error(413);return
            body=self.rfile.read(size) if size else b''
            if path.startswith('/api/rest_v1/'):
                self.safe_operation='rest='+path
                try:
                    status,payload,content_type=handle_rest(path, self.command, body)
                except Exception as error:
                    status,payload,content_type=502,('{"error":%s}'%json.dumps(str(error))).encode('utf8'),'application/json'
                self.send_response(status)
                self.send_header('Content-Type',content_type)
                self.send_header('Content-Length',str(len(payload)))
                self.send_header('Access-Control-Allow-Origin','*')
                self.end_headers()
                if self.command!='HEAD':self.wfile.write(payload)
                return
            if path==args.prefix:path+='/'
            if not path.startswith(args.prefix+'/'):self.send_error(404);return
            relative=path[len(args.prefix)+1:].rstrip('/') or 'index.php';parts=relative.split('/')
            if any(part in ['..','.'] or ':' in part or '\\' in part for part in parts):self.send_error(400);return
            php_index=next((i for i,part in enumerate(parts) if part.lower().endswith('.php')),None)
            file=root.joinpath(*(parts if php_index is None else parts[:php_index+1])).resolve()
            if php_index is None and file.is_relative_to(root) and file.is_dir():
                parts.append('index.php');php_index=len(parts)-1;file=file/'index.php'
            if not file.is_relative_to(root) or not file.is_file():self.send_error(404);return
            if file.name.lower() in ['localsettings.php','wp-config.php'] or relative.lower().startswith(('maintenance/','vendor/','data/')):self.send_error(403);return
            if php_index is None:
                # Only public asset directories are served directly.
                if not relative.startswith(('resources/','skins/','extensions/','images/','wp-content/','wp-includes/','wp-admin/')):self.send_error(403);return
                asset=file.read_bytes();self.send_response(200);self.send_header('Content-Type',mimetypes.guess_type(file.name)[0] or 'application/octet-stream');self.send_header('Content-Length',str(len(asset)));self.end_headers()
                if self.command!='HEAD':self.wfile.write(asset)
                return
            if file.name.lower()=='api.php':
                parameters=urllib.parse.parse_qs(url.query)
                if self.headers.get('Content-Type','').startswith('application/x-www-form-urlencoded'):
                    parameters.update(urllib.parse.parse_qs(body.decode('utf-8',errors='replace')))
                # Only API operation names, never credentials, cookies, tokens, titles or text.
                self.safe_operation=' '.join(key+'='+re.sub(r'[^a-zA-Z0-9_|-]','',parameters.get(key,[''])[0])[:80] for key in ['action','meta','list','prop'])
            script=args.prefix+'/'+ '/'.join(parts[:php_index+1]);extra='/'+ '/'.join(parts[php_index+1:]) if len(parts)>php_index+1 else ''
            env=dict(os.environ);env['PATH']=str(php.parent)+os.pathsep+env.get('PATH','')
            env.update(GATEWAY_INTERFACE='CGI/1.1',SERVER_SOFTWARE='LTB-local-CGI',SERVER_PROTOCOL=self.request_version,SERVER_NAME='127.0.0.1',SERVER_ADDR='127.0.0.1',SERVER_PORT=str(args.port),REMOTE_ADDR=self.client_address[0],REMOTE_PORT=str(self.client_address[1]),DOCUMENT_ROOT=str(root),SCRIPT_FILENAME=str(file),SCRIPT_NAME=script,PHP_SELF=script+extra,PATH_INFO=extra,REQUEST_METHOD=self.command,REQUEST_URI=self.path,QUERY_STRING=url.query,CONTENT_LENGTH=str(size),CONTENT_TYPE=self.headers.get('Content-Type',''),REDIRECT_STATUS='200')
            for key,value in self.headers.items():
                if key.lower() not in ['content-length','content-type','proxy']:env['HTTP_'+key.upper().replace('-','_')]=value
            try:result=subprocess.run(php_command,input=body,capture_output=True,env=env,cwd=root,timeout=120)
            except subprocess.TimeoutExpired:self.send_error(504);return
            raw=result.stdout;separator=b'\r\n\r\n' if b'\r\n\r\n' in raw else b'\n\n'
            if separator not in raw:self.send_error(502,'PHP returned no CGI headers');return
            header,payload=raw.split(separator,1);headers=[];status=200
            for line in header.decode('iso-8859-1').splitlines():
                if ':' not in line:continue
                key,value=line.split(':',1);value=value.strip()
                if key.lower()=='status':status=int(value.split()[0])
                elif key.lower() not in ['connection','transfer-encoding','content-length']:headers.append((key,value))
            self.send_response(status)
            for key,value in headers:self.send_header(key,value)
            self.send_header('Content-Length',str(len(payload)));self.end_headers()
            if self.command!='HEAD':self.wfile.write(payload)
    server=http.server.ThreadingHTTPServer(('127.0.0.1',args.port),Handler)
    print('Listening on loopback port '+str(args.port),flush=True);server.serve_forever()

if __name__=='__main__':main()
