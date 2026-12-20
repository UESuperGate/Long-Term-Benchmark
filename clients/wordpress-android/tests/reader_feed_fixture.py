"""Real HTTP Reader menu/feed/guest extension, only when explicitly assembled."""
import copy
import re
from urllib.parse import parse_qs,urlsplit
from reader_harmony_scenario import configure_reader

def configure_reader_feed(inputs,preload=False):
    configure_reader(inputs);inputs['readerFailures']={}
    owner=inputs['accounts'][0];prototype=owner['readerPosts']['701:91']
    for number in (91,92,93,94,95,101,102,103,104,105,111):
        minute='01' if 101<=number<=105 else '00';second=(160 if minute=='01' else 150)-number
        post=copy.deepcopy(prototype);post.update(ID=number,title='Feed &amp;amp; <b>story '+str(number)+'</b>',date='2026-12-17T00:'+minute+':'+str(second).zfill(2)+'Z',excerpt='<p>Complete feed summary '+str(number)+'</p>',author={'name':'Independent publisher'})
        post['discussion']['comment_count']=0
        owner['readerPosts']['701:'+str(number)]=post;owner['readerComments']['701:'+str(number)]=[]
    rss=copy.deepcopy(prototype);rss.update(ID=959,site_ID=0,feed_ID=88,feed_item_ID=959,is_external=True,title='An actual RSS feed post',date='2026-12-17T00:00:49Z',site_URL='https://rss.example/',site_name='RSS publisher',excerpt='RSS full summary',is_following=False)
    rss['discussion']={'comment_count':0,'comments_open':False};rss['meta']['data']['site']={'ID':0,'name':'RSS publisher','URL':'https://rss.example/','is_private':False,'jetpack':False};owner['readerPosts']['0:959']=rss;owner['readerComments']['0:959']=[]
    discover=copy.deepcopy(prototype);discover.update(ID=1010,site_ID=53424024,title='Editors selected this original post',date='2026-12-17T00:00:50Z',excerpt='Discover editorial summary',discover_metadata={'featured_post_wpcom_data':{'blog_id':701,'post_id':111},'discover_fp_post_formats':[{'slug':'standard-pick'}]})
    discover['meta']['data']['site']['ID']=53424024;owner['readerPosts']['53424024:1010']=discover
    inputs['readerFeed']={'stage':'initial','failures':[]}
    if preload:
        # Legitimate cacheable CDN assets, not a product/cache injection.
        inputs['readerAssetStatus']=200
        for asset in inputs['readerAssets'].values():asset['cacheControl']='public, max-age=3600'
        css=inputs['readerAssets']['/reader-mobile.css']
        import base64
        css['base64']=base64.b64encode(base64.b64decode(css['base64'])+b'.reader-prefetch-proof{color:rgb(19,47,83)}').decode()
        for post in owner['readerPosts'].values():post['content']=post['content'].replace('<p>Full Reader body','<p class="reader-prefetch-proof">Full Reader body')

def serve_reader_feed(handler,scenario,evidence,guard,lookup):
    if 'readerFeed' not in scenario:return False
    target=urlsplit(handler.path);path=target.path.rstrip('/');query=parse_qs(target.query,keep_blank_values=True)
    feed=scenario['readerFeed'];owner=scenario['accounts'][0]
    account=lookup(handler.headers.get('Authorization',''));authenticated=account is not None
    supplied=bool(handler.headers.get('Authorization'))
    if supplied and not authenticated:
        evidence['deniedRequests']+=1;handler.reply(401,{'error':'invalid_token'});return True
    def respond(status,payload,kind):
        evidence.setdefault('readerFeedRequests',[]).append({'kind':kind,'path':path,'query':query,'authenticated':authenticated,'authorizationSupplied':supplied,'status':status})
        handler.reply(status,payload)
    if path=='/rest/v1.3/read/menu':
        if set(query)!={'locale'} or len(query['locale'])!=1:respond(400,{'error':'invalid_menu_locale'},'menu');return True
        origin='http://127.0.0.1:'+str(handler.server.server_port)
        respond(200,{'default':{'following':{'slug':'following','title':'Followed Sites','display_name':'Following from API','URL':origin+'/rest/v1.3/read/following'},'liked':{'slug':'liked','title':'Likes','display_name':'Likes','URL':origin+'/rest/v1.3/read/liked'},'discover':{'slug':'discover','title':'Discover','display_name':'Discover','URL':origin+'/rest/v1.3/read/sites/53424024/posts'}},'subscribed':{'photography':{'slug':'photography','title':'Photography','display_name':'Photography','URL':origin+'/rest/v1.3/read/tags/photography/posts'}}},'menu');return True
    stream=path in ('/rest/v1.2/read/following','/rest/v1.2/read/liked','/rest/v1.2/read/tags/photography/posts','/rest/v1.2/read/sites/53424024/posts')
    if stream:
        if query.get('number')!=['20'] or query.get('order')!=['DESC'] or query.get('meta')!=['site,likes'] or set(query)-{'number','order','meta','before'}:
            respond(400,{'error':'invalid_feed_query'},'stream');return True
        with guard:
            failures=feed['failures'];status=failures.pop(0) if failures else 200;stage=feed['stage']
            if path.endswith('53424024/posts'):keys=['53424024:1010']
            elif path.endswith('/liked'):keys=['701:92']
            elif path.endswith('/photography/posts'):keys=['0:959']
            elif stage=='empty':keys=[]
            elif 'before' in query:
                keys=['701:94','701:95'] if stage=='initial' else ['701:103','701:104','701:105']
            elif stage=='gap':keys=['701:101','701:102','701:103']
            else:keys=['701:91','701:92','701:93']
            payload={'posts':[copy.deepcopy(owner['readerPosts'][key]) for key in keys]}
        respond(status,payload if status==200 else {'error':'temporary_feed_failure'},'stream');return True
    match=re.fullmatch(r'/rest/v1\.3/read/feed/88/posts/959',path)
    detail=re.fullmatch(r'/rest/v1\.[12]/read/sites/(\d+)/posts/(\d+)',path)
    if match or detail:
        if query!={'meta':['site,likes']}:respond(400,{'error':'invalid_post_query'},'post');return True
        key='0:959' if match else detail[1]+':'+detail[2]
        with guard:post=copy.deepcopy(owner['readerPosts'].get(key))
        if post and post.get('meta',{}).get('data',{}).get('site',{}).get('is_private') and not authenticated:respond(403,{'error':'private_post'},'post')
        else:respond(200 if post else 404,post or {'error':'unknown_post'},'post')
        return True
    comments=re.fullmatch(r'/rest/v1\.1/sites/(\d+)/posts/(\d+)/replies',path)
    if comments and (not supplied or comments[1]=='0'):
        valid=set(query)=={'number','meta','force','hierarchical','order','page'} and query['number'] in (['1'],['20']) and query['meta']==['likes'] and query['force']==['wpcom'] and query['hierarchical']==['true'] and query['order']==['ASC'] and query['page']==['1']
        if not valid:respond(400,{'error':'invalid_guest_comments_query'},'comments');return True
        key=comments[1]+':'+comments[2]
        with guard:rows=copy.deepcopy(owner['readerComments'].get(key))
        respond(200 if rows is not None else 404,{'comments':rows or []},'comments');return True
    if path=='/rest/v1.1/read/feed/88':
        respond(200,{'feed_ID':88,'feed_URL':'https://rss.example/feed.xml','URL':'https://rss.example/'},'feed-info');return True
    return False

def serve_reader_feed_post(handler,scenario,evidence,guard):
    if 'readerFeed' not in scenario:return False
    target=urlsplit(handler.path)
    if target.path not in ('/rest/v1.1/read/following/mine/new','/rest/v1.1/read/following/mine/delete'):return False
    query=parse_qs(target.query,keep_blank_values=True)
    if query.get('url')!=['https://rss.example/feed.xml']:return False
    account=handler.authenticated()
    if account is None:return True
    following=target.path.endswith('/new')
    if query!=({'source':['android'],'url':['https://rss.example/feed.xml']} if following else {'url':['https://rss.example/feed.xml']}):
        handler.reply(400,{'error':'invalid_feed_follow_query'});return True
    length=int(handler.headers.get('Content-Length','0'))
    if length!=0:handler.reply(400,{'error':'unexpected_follow_body'});return True
    with guard:
        post=account.get('readerPosts',{}).get('0:959')
        if post:post['is_following']=following
        evidence.setdefault('readerFeedRequests',[]).append({'kind':'feed-follow','path':target.path,'query':query,'authenticated':True,'status':200 if post else 404})
    handler.reply(200 if post else 404,{'subscribed':following});return True
