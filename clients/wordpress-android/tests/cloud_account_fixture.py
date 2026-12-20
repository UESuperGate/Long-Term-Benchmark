"""Stateful, source-shaped external cloud account/OTP/statistics service.

No client UI or business state is written by this service. Accounts, periods and
faults are explicit scenario inputs shared by either client; tokens require a
valid password and, where configured, a valid second factor.
"""
from contextlib import contextmanager
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import copy
import datetime
import json
import re
import secrets
import socket
import threading
from urllib.parse import parse_qs, unquote, urlsplit


class ExclusiveLoopbackHTTPServer(ThreadingHTTPServer):
    # On Windows SO_REUSEADDR can let two live listeners bind the same port,
    # silently delivering this fixture's requests to another project's server.
    allow_reuse_address = False

    def server_bind(self):
        if hasattr(socket, 'SO_EXCLUSIVEADDRUSE'):
            self.socket.setsockopt(socket.SOL_SOCKET, socket.SO_EXCLUSIVEADDRUSE, 1)
        super().server_bind()


def period_key(unit, value):
    if unit == 'week':
        assert re.fullmatch(r'\d{4}W\d{2}W\d{2}', value), 'Native weeks use yyyyWMMWdd, not ISO week numbers'
        date = datetime.date.fromisoformat(value.replace('W', '-'))
        return date - datetime.timedelta(days=date.weekday())
    if unit == 'month':
        assert re.fullmatch(r'\d{4}-\d{2}', value)
        return datetime.date.fromisoformat(value + '-01')
    assert re.fullmatch(r'\d{4}-\d{2}-\d{2}', value), 'Native years use a full yyyy-MM-dd period'
    date = datetime.date.fromisoformat(value)
    return datetime.date(date.year, 1, 1) if unit == 'year' else date


@contextmanager
def cloud_account_fixture(scenario, evidence, port=0):
    scenario = copy.deepcopy(scenario)
    accounts = scenario['accounts']
    legacy = scenario.get('authProtocol') == 'fluxc-2.53.0'
    assert accounts and all(set(('username', 'password', 'id', 'sites')) <= set(a) for a in accounts)
    if not scenario.get('allowMalformedStatsPeriods', False):
        for account in accounts:
            for statistics in account.get('statistics', {}).values():
                for unit, rows in statistics.items():
                    for row in rows:
                        period_key(unit, row[0])
    tokens = {}
    next_comment_id = [5000]
    failures = list(scenario.get('statsFailures', []))
    stats_status = [scenario.get('statsStatus', 200)]
    insight_failures = copy.deepcopy(scenario.get('insightFailures', {}))
    latest_failures = copy.deepcopy(scenario.get('latestPostFailures', {}))
    guard = threading.RLock()
    evidence.update(serverStopped=True, listenerStarted=False, passwordRequests=0, rejectedCredentials=0, challenges=0, invalidOTP=0,
                    smsResends=0, issuedTokens=0, revokedTokens=0, deniedRequests=0,
                    accountReads=0, siteReads=0, statsRequests=[], insightRequests=[], requests=[], settingsWrites=0)

    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *_):
            pass

        def reply(self, status, data):
            evidence['requests'].append({'method': self.command, 'path': urlsplit(self.path).path, 'status': status})
            raw = json.dumps(data).encode()
            self.send_response(status)
            self.send_header('Content-Type', 'application/json')
            self.send_header('Content-Length', str(len(raw)))
            self.send_header('Cache-Control', 'no-store')
            self.end_headers()
            self.wfile.write(raw)

        def authenticated(self):
            value = self.headers.get('Authorization', '')
            with guard:
                account = tokens.get(value[7:]) if value.startswith('Bearer ') else None
            if account is None:
                evidence['deniedRequests'] += 1
                self.reply(401, {'error': 'invalid_token'})
            return account

        def challenge(self, account):
            evidence['challenges'] += 1
            if legacy:
                self.reply(400, {'error': 'needs_2fa'})
                return
            self.reply(200, {'data': {'user_id': str(account['id']),
                                     'two_step_supported_auth_types': ['authenticator', 'sms']}})

        def do_POST(self):
            target = urlsplit(self.path)
            if 'readerFeed' in scenario:
                from reader_feed_fixture import serve_reader_feed_post
                if serve_reader_feed_post(self,scenario,evidence,guard):return
            new_comment = re.fullmatch(r'/rest/v1\.1/sites/([1-9][0-9]*)/(posts|comments)/([1-9][0-9]*)/replies/new',target.path)
            comment_like = re.fullmatch(r'/rest/v1\.1/sites/([1-9][0-9]*)/comments/([1-9][0-9]*)/likes/(new|mine/delete)',target.path)
            if new_comment or comment_like:
                account=self.authenticated()
                if account is None:return
                length=int(self.headers.get('Content-Length','0'))
                if not 0<=length<=1048576:self.reply(400,{'error':'invalid_comment_content'});return
                raw=self.rfile.read(length)
                with guard:
                    site_id=(new_comment or comment_like)[1]
                    pages=account.get('readerComments',{})
                    if new_comment and new_comment[2]=='posts':key=site_id+':'+new_comment[3];parent_id=0
                    else:
                        parent_id=int(new_comment[3] if new_comment else comment_like[2])
                        key=next((name for name,rows in pages.items() if name.split(':')[0]==site_id and any(row.get('ID')==parent_id for row in rows)),None)
                    document=account.get('readerPosts',{}).get(key)
                    action='comment' if new_comment else 'commentLike' if comment_like[3]=='new' else 'commentUnlike'
                    failures=scenario.get('readerFailures',{}).get(str(key)+':'+action,[])
                    status=failures.pop(0) if failures else 200
                    if document is None or key not in pages:status=404
                    if status==200 and new_comment:
                        try:form=json.loads(raw)
                        except (ValueError,UnicodeDecodeError):form={}
                        if set(form)!={'content'} or not isinstance(form['content'],str) or not form['content']:status=400
                        elif not document.get('discussion',{}).get('comments_open',document.get('comments_open',False)):status=403
                        else:
                            next_comment_id[0]+=1
                            payload={'ID':next_comment_id[0],'post':{'ID':int(key.split(':')[1])},'parent':{'ID':parent_id},'status':'approved','content':form['content'],
                              'date':'2026-12-17T00:00:00Z','author':{'ID':account['id'],'name':account.get('displayName',account['username'])},'meta':{'data':{'likes':{'found':0,'i_like':False}}}}
                            pages[key].append(payload)
                            count=document.get('discussion',{}).get('comment_count',document.get('comment_count',0))+1
                            document['comment_count']=count
                            if 'discussion' in document:document['discussion']['comment_count']=count
                            latest=account.get('latestPosts',{}).get(str(site_id),{}).get('posts',{}).get('posts',[])
                            for item in latest:
                                if str(item.get('ID'))==key.split(':')[1]:item.setdefault('discussion',{})['comment_count']=count
                            summary=account.get('insights',{}).get(str(site_id),{}).get('summary',{})
                            if 'comments' in summary:summary['comments']+=1
                    elif status==200:
                        row=next(value for value in pages[key] if value['ID']==parent_id)
                        likes=row.setdefault('meta',{}).setdefault('data',{}).setdefault('likes',{'found':0,'i_like':False})
                        liked=comment_like[3]=='new'
                        if likes.get('i_like',False)!=liked:likes['found']=max(0,likes.get('found',0)+(1 if liked else -1))
                        likes['i_like']=liked;payload={'success':True}
                    evidence.setdefault('readerRequests',[]).append({'siteId':int(site_id),'postId':int(key.split(':')[1]) if key else None,'action':action,'method':'POST','status':status})
                self.reply(status,payload if status==200 else {'error':'configured_reader_comment_failure'})
                return
            like = re.fullmatch(r'/rest/v1\.1/sites/([1-9][0-9]*)/posts/([1-9][0-9]*)/likes/(new|mine/delete)', target.path)
            follow = re.fullmatch(r'/rest/v1\.1/sites/([1-9][0-9]*)/follows/(new|mine/delete)', target.path)
            follow_url = target.path == '/rest/v1.1/read/following/mine/delete'
            if like or follow or follow_url:
                account = self.authenticated()
                if account is None:
                    return
                length = int(self.headers.get('Content-Length', '0'))
                if not 0 <= length <= 8192:
                    self.reply(400, {'error': 'invalid_reader_action'})
                    return
                self.rfile.read(length)
                with guard:
                    documents = account.get('readerPosts', {})
                    if like:
                        key = like[1] + ':' + like[2]
                        document = documents.get(key)
                        action = 'like' if like[3] == 'new' else 'unlike'
                        faults = scenario.get('readerFailures', {}).get(key + ':' + action, [])
                        status = faults.pop(0) if faults else 200
                        status = status if document is not None else 404
                        if status == 200:
                            liked = action == 'like'
                            changed=document.get('i_like', False) != liked
                            if changed:
                                document['like_count'] = max(0, document.get('like_count', 0) + (1 if liked else -1))
                            document['i_like'] = liked
                            for item in account.get('latestPosts',{}).get(like[1],{}).get('posts',{}).get('posts',[]):
                                if str(item.get('ID'))==like[2]:item['like_count']=document.get('like_count',0)
                            summary=account.get('insights',{}).get(like[1],{}).get('summary',{})
                            if changed and 'likes' in summary:summary['likes']=max(0,summary['likes']+(1 if liked else -1))
                        payload = {'success': True}
                        site_id, post_id = int(like[1]), int(like[2])
                    else:
                        query = parse_qs(target.query, keep_blank_values=True)
                        following = follow is not None and follow[2] == 'new'
                        if follow_url:
                            valid = set(query) == {'url'} and len(query['url']) == 1
                            selected = [(key, value) for key, value in documents.items() if valid and
                                        (value.get('meta', {}).get('data', {}).get('site', {}).get('URL') or value.get('site_URL')) == query['url'][0]]
                        else:
                            valid = query == ({'source': ['android']} if following else {})
                            selected = [(key, value) for key, value in documents.items() if key.split(':')[0] == follow[1]]
                        site_id = int(selected[0][0].split(':')[0]) if selected else int(follow[1]) if follow else 0
                        post_id = None
                        action = 'follow' if following else 'unfollowByUrl' if follow_url else 'unfollow'
                        faults = scenario.get('readerFailures', {}).get(str(site_id) + ':' + action, [])
                        status = faults.pop(0) if faults else 200
                        status = status if selected and valid else 404
                        if status == 200:
                            for _, document in selected:
                                document['is_following'] = following
                        payload = {'subscribed': following} if follow_url else {'is_following': following}
                    evidence.setdefault('readerRequests', []).append({'siteId': site_id, 'postId': post_id, 'action': action, 'method': 'POST', 'status': status})
                self.reply(status, payload if status == 200 else {'error': 'configured_reader_failure'})
                return
            if target.path.rstrip('/') == '/rest/v1.1/me/settings':
                account = self.authenticated()
                if account is None:
                    return
                try:
                    length = int(self.headers.get('Content-Length', '0'))
                    assert 0 < length <= 8192
                    changes = json.loads(self.rfile.read(length))
                    assert isinstance(changes, dict) and set(changes) == {'tracks_opt_out'} and isinstance(changes['tracks_opt_out'], bool)
                except (ValueError, AssertionError):
                    self.reply(400, {'error': 'unsupported_settings_change'})
                    return
                account.setdefault('settings', {}).update(changes)
                evidence['settingsWrites'] += 1
                self.reply(200, changes)
                return
            is_login = target.path == '/wp-login.php' and parse_qs(target.query) == {'action': ['login-endpoint']}
            if legacy and is_login:
                self.reply(404, {'error': 'unknown_endpoint'})
                return
            if not is_login and target.path != '/oauth2/token':
                self.reply(404, {'error': 'unknown_endpoint'})
                return
            try:
                length = int(self.headers.get('Content-Length', '0'))
                if not 0 < length <= 8192:
                    raise ValueError()
                form = parse_qs(self.rfile.read(length).decode(), keep_blank_values=True)
            except (ValueError, UnicodeError):
                self.reply(400, {'error': 'invalid_request'})
                return
            evidence['passwordRequests'] += 1
            if (form.get('client_id') != [scenario['clientId']] or
                    form.get('client_secret') != [scenario['clientSecret']] or
                    form.get('grant_type') != ['password'] or
                    (('get_bearer_token' in form) if legacy else form.get('get_bearer_token') != ['true'])):
                self.reply(400, {'error': 'invalid_client'})
                return
            username = form.get('username', [''])[0]
            account = next((a for a in accounts if username.casefold() in
                            (a['username'].casefold(), a.get('email', '').casefold()) and
                            secrets.compare_digest(form.get('password', [''])[0].encode(), a['password'].encode())), None)
            if account is None:
                evidence['rejectedCredentials'] += 1
                self.reply(400, {'error': 'invalid_request', 'error_description': 'Incorrect username or password.'})
                return
            if is_login and form.get('wpcom_supports_2fa') != ['true']:
                self.reply(400, {'error': 'invalid_request'})
                return
            if account.get('otp'):
                if is_login or (legacy and not form.get('wpcom_otp', [''])[0] and form.get('wpcom_resend_otp') != ['true']):
                    self.challenge(account)
                    return
                if form.get('wpcom_resend_otp') == ['true'] and form.get('wpcom_otp', ['']) == ['']:
                    evidence['smsResends'] += 1
                    self.challenge(account)
                    return
                if form.get('wpcom_otp') != [account['otp']]:
                    evidence['invalidOTP'] += 1
                    self.reply(400, {'error': 'invalid_otp'})
                    return
            token = 'ltb-cloud-' + secrets.token_urlsafe(32)
            with guard:
                tokens[token] = account
            evidence['issuedTokens'] += 1
            if legacy:
                self.reply(200, {'access_token': token, 'blog_url': '', 'blog_id': '0', 'scope': 'global', 'token_type': 'bearer'})
            else:
                self.reply(200, {'data': {'bearer_token': token}} if is_login else {'access_token': token})

        def do_GET(self):
            target = urlsplit(self.path)
            path = target.path.rstrip('/')
            if path in scenario.get('readerAssets',{}):
                with guard:
                    asset=copy.deepcopy(scenario['readerAssets'][path]);status=scenario.get('readerAssetStatus',200)
                import base64
                raw=base64.b64decode(asset['base64']) if status==200 else b'Unavailable'
                self.send_response(status);self.send_header('Content-Type',asset['contentType'] if status==200 else 'text/plain');self.send_header('Content-Length',str(len(raw)))
                if 'cacheControl' in asset:self.send_header('Cache-Control',asset['cacheControl'] if status==200 else 'no-store')
                self.end_headers();self.wfile.write(raw)
                record={'path':path,'method':'GET','bytes':len(raw)}
                if 'readerAssetStatus' in scenario:record['status']=status
                evidence.setdefault('readerAssetRequests',[]).append(record)
                return
            if path in ('/wpcom/v2/mobile/feature-flags', '/wpcom/v2/mobile/remote-config'):
                self.reply(200, {})
                return
            options = re.fullmatch(r'/rest/v1\.1/users/([^/]+)/auth-options', path)
            if options:
                username = unquote(options[1]).casefold()
                exists = any(username in (a['username'].casefold(), a.get('email', '').casefold()) for a in accounts)
                self.reply(200, {'passwordless': False, 'email_verified': True}) if exists else self.reply(404, {'error': 'unknown_user'})
                return
            if 'readerFeed' in scenario:
                from reader_feed_fixture import serve_reader_feed
                def lookup(header):
                    with guard:return tokens.get(header[7:]) if header.startswith('Bearer ') else None
                if serve_reader_feed(self,scenario,evidence,guard,lookup):return
            account = self.authenticated()
            if account is None:
                return
            comments = re.fullmatch(r'/rest/v1\.1/sites/([1-9][0-9]*)/posts/([1-9][0-9]*)/replies',path)
            if comments:
                query=parse_qs(target.query,keep_blank_values=True);query.pop('locale',None)
                valid=set(query)=={'number','meta','force','hierarchical','order','page'} and query['number'] in (['1'],['20']) and query['meta']==['likes'] and query['force']==['wpcom'] and query['hierarchical']==['true'] and query['order']==['ASC'] and len(query['page'])==1 and re.fullmatch(r'[1-9][0-9]*',query['page'][0])
                if not valid:self.reply(400,{'error':'invalid_reader_comment_query'});return
                key=comments[1]+':'+comments[2]
                with guard:
                    rows=account.get('readerComments',{}).get(key)
                    comment_faults=scenario.get('readerFailures',{}).get(key+':comments',[]);status=(comment_faults.pop(0) if comment_faults else 200) if rows is not None else 404
                    count,page=int(query['number'][0]),int(query['page'][0])
                    payload={'found':len(rows),'comments':copy.deepcopy(rows[(page-1)*count:page*count])} if rows is not None else {}
                    evidence.setdefault('readerRequests',[]).append({'siteId':int(comments[1]),'postId':int(comments[2]),'action':'comments','method':'GET','status':status,'page':page,'number':count})
                self.reply(status,payload if status==200 else {'error':'configured_reader_comments_failure'});return
            reader = re.fullmatch(r'/rest/v1\.[12]/read/sites/([1-9][0-9]*)/posts/([1-9][0-9]*)', path)
            if reader:
                query = parse_qs(target.query, keep_blank_values=True)
                locale = query.pop('locale', None)
                if query != {'meta': ['site,likes']} or (locale is not None and (len(locale) != 1 or not re.fullmatch(r'[A-Za-z]{2,3}(?:[-_][A-Z]{2})?', locale[0]))):
                    self.reply(400, {'error': 'invalid_reader_fields'})
                    return
                with guard:
                    key = reader[1] + ':' + reader[2]
                    document = copy.deepcopy(account.get('readerPosts', {}).get(key))
                    faults = scenario.get('readerFailures', {}).get(key + ':read', [])
                    status = (faults.pop(0) if faults else 200) if document is not None else 404
                    evidence.setdefault('readerRequests', []).append({'siteId': int(reader[1]), 'postId': int(reader[2]), 'action': 'read', 'method': 'GET', 'status': status, 'apiVersion':'1.2' if '/v1.2/' in path else '1.1'})
                self.reply(status, document if status == 200 else {'error': 'configured_reader_failure'})
                return
            if path == '/rest/v1.1/me':
                evidence['accountReads'] += 1
                self.reply(200, {**account.get('profile', {}), 'ID': account['id'], 'username': account['username'],
                                 'display_name': account.get('displayName', account['username']),
                                 'email': account.get('email', ''), 'site_count': len(account['sites'])})
                return
            if path in ('/rest/v1.1/me/sites', '/rest/v1.2/me/sites'):
                evidence['siteReads'] += 1
                self.reply(200, {'sites': account['sites']})
                return
            if path == '/rest/v1.1/me/settings':
                self.reply(200, {**account.get('settings', {}), 'user_login': account['username'], 'display_name': account.get('displayName', account['username']),
                                 'two_step_enabled': bool(account.get('otp')), 'tracks_opt_out': account.get('settings', {}).get('tracks_opt_out', True),
                                 'primary_site_ID': account['sites'][0]['ID'] if account['sites'] else 0})
                return
            if path == '/rest/v1.1/me/sites/features':
                self.reply(200, {'sites': {}})
                return
            if path == '/rest/v1.2/read/following/mine':
                self.reply(200, {'subscriptions': [], 'total': 0})
                return
            site_detail = re.fullmatch(r'/rest/v1\.1/sites/([1-9][0-9]*)', path)
            if site_detail:
                site = next((row for row in account['sites'] if str(row['ID']) == site_detail[1]), None)
                self.reply(200, site) if site else self.reply(403, {'error': 'forbidden'})
                return
            latest = re.fullmatch(r'/rest/v1\.1/sites/([1-9][0-9]*)/(?:posts|stats/post/([1-9][0-9]*))', path)
            if latest:
                site_id, post_id = latest[1], latest[2]
                if not any(str(row['ID']) == site_id for row in account['sites']):
                    self.reply(403, {'error': 'forbidden'})
                    return
                configured = account.get('latestPosts', {}).get(site_id, {})
                if post_id is None:
                    query = parse_qs(target.query, keep_blank_values=True)
                    locale = query.pop('locale', None)
                    if locale is not None and (len(locale) != 1 or not re.fullmatch(r'[A-Za-z]{2,3}(?:[-_][A-Z]{2})?', locale[0])):
                        self.reply(400, {'error': 'invalid_locale'})
                        return
                    expected = {'order_by': ['date'], 'number': ['1'], 'type': ['post'],
                                'fields': ['ID,title,URL,discussion,like_count,date,featured_image']}
                    if query != expected:
                        evidence.setdefault('latestPostInvalidQueryKeys', []).append(sorted(query))
                        self.reply(400, {'error': 'invalid_latest_post_query'})
                        return
                    payload = configured.get('posts')
                else:
                    payload = configured.get('statistics', {}).get(post_id)
                with guard:
                    faults = latest_failures.get(site_id + ':' + (post_id or 'posts'), [])
                    status = (faults.pop(0) if faults else 200) if payload is not None else 404
                evidence.setdefault('latestPostRequests', []).append({'siteId': int(site_id), 'postId': post_id, 'status': status})
                self.reply(status, payload if status == 200 else {'error': 'configured_service_failure' if payload is not None else 'unconfigured_latest_post'})
                return
            insight = re.fullmatch(r'/rest/v1\.1/sites/([1-9][0-9]*)/stats(?:/(summary|insights))?', path)
            if insight:
                site_id = insight[1]
                if not any(str(row['ID']) == site_id for row in account['sites']):
                    self.reply(403, {'error': 'forbidden'})
                    return
                kind = 'popular' if insight[2] == 'insights' else 'summary' if insight[2] else 'allTime'
                payload = account.get('insights', {}).get(site_id, {}).get(kind)
                if payload is None:
                    self.reply(404, {'error': 'unconfigured_insights'})
                    return
                with guard:
                    faults = insight_failures.get(site_id + ':' + kind, [])
                    status = faults.pop(0) if faults else 200
                evidence['insightRequests'].append({'siteId': int(site_id), 'kind': kind, 'status': status})
                self.reply(status, payload if status == 200 else {'error': 'configured_service_failure'})
                return
            stats = re.fullmatch(r'/rest/v1\.1/sites/([1-9][0-9]*)/stats/visits', path)
            if not stats:
                self.reply(404, {'error': 'unknown_endpoint'})
                return
            site_id = int(stats[1])
            if not any(site['ID'] == site_id for site in account['sites']):
                self.reply(403, {'error': 'forbidden'})
                return
            query = parse_qs(target.query, keep_blank_values=True)
            locale = query.pop('locale', None)
            if locale is not None and (len(locale) != 1 or not re.fullmatch(r'[A-Za-z]{2,3}(?:[-_][A-Za-z0-9]{2,8})*', locale[0])):
                self.reply(400, {'error': 'invalid_request_locale'})
                return
            try:
                assert set(query) == {'unit', 'quantity', 'date'} and all(len(v) == 1 for v in query.values())
                unit, date, quantity = query['unit'][0], query['date'][0], int(query['quantity'][0])
                assert unit in ('day', 'week', 'month', 'year') and 0 < quantity <= 100
                assert re.fullmatch(r'\d{4}-\d{2}-\d{2}', date)
                anchor = datetime.date.fromisoformat(date)
            except (AssertionError, ValueError):
                self.reply(400, {'error': 'invalid_request'})
                return
            with guard:
                status = failures.pop(0) if failures else stats_status[0]
            observed = {'siteId': site_id, 'unit': unit, 'date': date, 'quantity': quantity, 'status': status}
            evidence['statsRequests'].append(observed)
            if status != 200:
                self.reply(status, {'error': 'configured_service_failure'})
                return
            periods = account.get('statistics', {}).get(str(site_id), {}).get(unit)
            if periods is None:
                observed['status'] = 404
                self.reply(404, {'error': 'unconfigured_statistics'})
                return
            period_end = anchor
            if unit == 'week':
                period_end = anchor - datetime.timedelta(days=anchor.weekday())
            elif unit == 'month':
                period_end = datetime.date(anchor.year, anchor.month, 1)
            elif unit == 'year':
                period_end = datetime.date(anchor.year, 1, 1)
            if not scenario.get('allowMalformedStatsPeriods', False):
                periods = [row for row in periods if period_key(unit, row[0]) <= period_end]
            self.reply(200, {'date': date, 'unit': unit,
                             'fields': ['period', 'views', 'visitors', 'likes', 'reblogs', 'comments', 'posts'],
                             'data': periods[-quantity:]})

    with ExclusiveLoopbackHTTPServer(('127.0.0.1', port), Handler) as server:
        evidence['exclusiveListener'] = hasattr(socket, 'SO_EXCLUSIVEADDRUSE')
        evidence['listenerStarted'] = True
        evidence['serverStopped'] = False
        worker = threading.Thread(target=server.serve_forever, daemon=True)
        worker.start()

        def revoke():
            with guard:
                evidence['revokedTokens'] += len(tokens)
                tokens.clear()

        def set_stats_status(status):
            assert status in (200, 503)
            with guard:
                stats_status[0] = status

        def set_latest_post_empty(account_id, site_id):
            with guard:
                account = next(row for row in accounts if row['id'] == account_id)
                assert str(site_id) in account.get('latestPosts', {})
                account['latestPosts'][str(site_id)]['posts'] = {'found': 0, 'posts': []}
                evidence.setdefault('externalLatestPostTransitions', []).append({'accountId': account_id, 'siteId': site_id, 'found': 0})

        def set_latest_post_no_engagement(account_id, site_id):
            # Change only this independent service's source data. The app must
            # force its real two-step request and derive its own no-data/share UI.
            with guard:
                account = next(row for row in accounts if row['id'] == account_id)
                configured = account['latestPosts'][str(site_id)]
                assert configured['posts']['found'] > 0
                for post in configured['posts']['posts']:
                    post['like_count'] = 0
                    post.setdefault('discussion', {})['comment_count'] = 0
                for post in configured['statistics'].values():
                    post['views'] = 0
                    if post.get('fields', [])[:2] == ['period', 'views']:
                        for row in post.get('data', []):
                            row[1] = 0
                evidence.setdefault('externalLatestPostTransitions', []).append({'accountId': account_id, 'siteId': site_id, 'noEngagement': True})

        def set_reader_failures(key, statuses):
            assert re.fullmatch(r'[1-9][0-9]*:[1-9][0-9]*:(read|comments|like|comment|commentLike)',key)
            assert isinstance(statuses,list) and all(status in (200,403,503) for status in statuses)
            with guard:
                scenario.setdefault('readerFailures',{})[key]=list(statuses)
                evidence.setdefault('externalReaderTransitions',[]).append({'key':key,'statuses':list(statuses)})

        def is_active_token(value):
            with guard:return value in tokens

        def set_reader_content(account_id,key,content):
            assert isinstance(content,str) and re.fullmatch(r'[1-9][0-9]*:[1-9][0-9]*',key)
            with guard:
                account=next(row for row in accounts if row['id']==account_id)
                account['readerPosts'][key]['content']=content
                evidence.setdefault('externalReaderTransitions',[]).append({'key':key,'contentChanged':True})
        def set_reader_asset_status(status):
            assert status in (200,503)
            with guard:
                scenario['readerAssetStatus']=status;evidence.setdefault('externalReaderAssetTransitions',[]).append({'status':status})

        def set_reader_feed(stage=None,failures=None):
            assert 'readerFeed' in scenario
            assert stage is None or stage in ('initial','gap','empty')
            assert failures is None or all(status in (200,503) for status in failures)
            with guard:
                if stage is not None:scenario['readerFeed']['stage']=stage
                if failures is not None:scenario['readerFeed']['failures']=list(failures)
                evidence.setdefault('externalFeedTransitions',[]).append({'stage':stage,'failures':failures})

        try:
            yield {'origin': 'http://127.0.0.1:' + str(server.server_port), 'revoke': revoke, 'setStatsStatus': set_stats_status,
                   'setLatestPostEmpty': set_latest_post_empty, 'setLatestPostNoEngagement': set_latest_post_no_engagement,
                   'setReaderFailures':set_reader_failures,'isActiveToken':is_active_token,'setReaderContent':set_reader_content,'setReaderFeed':set_reader_feed,'setReaderAssetStatus':set_reader_asset_status}
        finally:
            server.shutdown()
            worker.join()
            with guard:
                evidence['cleanupTokensInvalidated'] = len(tokens)
                tokens.clear()
                evidence['activeTokensAfterCleanup'] = len(tokens)
            evidence['serverStopped'] = not worker.is_alive()
