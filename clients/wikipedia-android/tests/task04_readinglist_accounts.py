"""Account-scoped external ReadingLists contract; never substitutes client state.

The ordinary constructor verifies the client's real MediaWiki cookie and CSRF
token on the existing local service. Unit tests may supply an explicit verifier;
there is no HTTP option for bypassing authentication.
"""
from datetime import datetime
import http.client
import json
import os
from pathlib import Path
import re
import sys
import threading
import urllib.parse

ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/'scripts'))
from serve_readinglists_mock import ReadingListsStore,dispatch


class MediaWikiIdentity:
    def api(self,cookie,params):
        connection=http.client.HTTPConnection('127.0.0.1',18765,timeout=30)
        encoded=urllib.parse.urlencode({'format':'json','formatversion':2,**params}).encode()
        try:
            connection.request('POST','/w/api.php',body=encoded,headers={'Host':'localhost',
                'Content-Type':'application/x-www-form-urlencoded','Content-Length':str(len(encoded)),
                'Cookie':cookie,'User-Agent':'LTB-ReadingLists-Account-Boundary/1.0'})
            response=connection.getresponse()
            if response.status!=200:raise RuntimeError('MediaWiki authentication boundary unavailable')
            return json.loads(response.read())
        finally:connection.close()

    def owner(self,cookie):
        if not cookie:return None
        user=self.api(cookie,{'action':'query','meta':'userinfo'}).get('query',{}).get('userinfo',{})
        identity=user.get('id')
        if not isinstance(identity,int) or identity<=0 or 'anon' in user:return None
        if not isinstance(user.get('name'),str) or re.match(r'^~\d{4}-.+',user['name']):return None
        return str(identity)

    def csrf(self,cookie,token):
        return bool(token) and self.api(cookie,{'action':'checktoken','type':'csrf','token':token}).get('checktoken',{}).get('result')=='valid'


def _encode(value):
    if isinstance(value,datetime):return {'__ltb_datetime__':value.isoformat()}
    raise TypeError('Unsupported mock state field')

def _decode(value):
    if set(value)=={'__ltb_datetime__'}:return datetime.fromisoformat(value['__ltb_datetime__'])
    return value


class ReadingListAccounts:
    fields=('setup','next_list_id','next_entry_id','lists','entries','events','created_at')

    def __init__(self,path,verifier=None,controlled_setup_401_once=False):
        self.path=Path(path).resolve()
        assert self.path.is_relative_to(ROOT/'audits'), 'Mock state must belong to this audit'
        self.verifier=verifier if verifier is not None else MediaWikiIdentity()
        self.lock=threading.RLock();self.stores={}
        self.controlled_setup_401_once=controlled_setup_401_once
        self.controlled_setup_fault_consumed=False
        if self.path.exists():
            state=json.loads(self.path.read_text(encoding='utf8'),object_hook=_decode)
            assert state['schema']==1 and isinstance(state['owners'],dict)
            for owner,fields in state['owners'].items():
                assert owner.isdigit() and int(owner)>0 and set(fields)==set(self.fields)
                store=ReadingListsStore()
                for field in self.fields:setattr(store,field,fields[field])
                store.lists={int(key):value for key,value in store.lists.items()}
                store.entries={int(key):value for key,value in store.entries.items()}
                self.stores[owner]=store

    def persist(self):
        state={'schema':1,'owners':{owner:{field:getattr(store,field) for field in self.fields}
                                   for owner,store in self.stores.items()}}
        self.path.parent.mkdir(parents=True,exist_ok=True)
        temporary=self.path.with_suffix(self.path.suffix+'.tmp')
        with temporary.open('w',encoding='utf8') as stream:
            json.dump(state,stream,default=_encode,ensure_ascii=False)
            stream.flush();os.fsync(stream.fileno())
        os.replace(temporary,self.path)

    def handle(self,method,path,query,body,cookie):
        # Validate only actual account session/token, never caller-supplied
        # owner, platform, role, task ID, package name or expected verdict.
        owner=self.verifier.owner(cookie)
        if owner is None:
            return 401,{'key':'notloggedin','errorKey':'notloggedin','title':'notloggedin'}
        assert owner.isdigit() and int(owner)>0
        if method in ['POST','PUT','DELETE']:
            token=(query.get('csrf_token') or [''])[0]
            if not self.verifier.csrf(cookie,token):
                return 400,{'key':'badtoken','errorKey':'badtoken','title':'badtoken'}
        assert path=='/api/rest_v1/data/lists' or path.startswith('/api/rest_v1/data/lists/') or path.startswith('/w/rest.php/readinglists/')
        with self.lock:
            # Optional external-response fixture only. Real account and CSRF
            # verification above are always required and cannot be bypassed.
            if self.controlled_setup_401_once and not self.controlled_setup_fault_consumed and method=='POST' and path.rstrip('/').endswith('/setup'):
                self.controlled_setup_fault_consumed=True
                return 401,{'key':'notloggedin','errorKey':'notloggedin','title':'Controlled external setup response fault'}
            store=self.stores.setdefault(owner,ReadingListsStore())
            status,payload=dispatch(store,method,path,query,body)
            # The service journal belongs to the mock, not Room or Library.
            # Persist errors too: a contract can commit before returning 5xx.
            self.persist()
            return status,payload
