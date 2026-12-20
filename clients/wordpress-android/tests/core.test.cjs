'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript'),source=path.resolve(__dirname,'../harmony/entry/src/main/ets/core'),cache=new Map();
function load(name){if(cache.has(name))return cache.get(name);const exports={};cache.set(name,exports);new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(source,name+'.ts'),'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exports,d=>load(d.replace('./','')));return exports;}
const {rpcResponse,rpcRequest,rpcObject,RpcFault,RpcBinary,RpcDate}=load('XmlRpc'),{WordPress,siteEndpoint}=load('WordPress');
const response=xml=>'<methodResponse><params><param><value>'+xml+'</value></param></params></methodResponse>';

test('lost WordPress session key allows sign-in and persists a replacement session', async () => {
  const files = new Map();
  const sessionPath = '/test/credentials-v2.enc';
  files.set(sessionPath, JSON.stringify({ schema: 2, iv: Buffer.alloc(12).toString('base64'),
    ciphertext: Buffer.alloc(16).toString('base64') }));
  let secret;
  const assetSecrets = new Map();
  const aliasOf = attrs => Buffer.from(attrs.get(1)).toString();
  const asset = {
    Tag: { ALIAS: 1, SECRET: 2, ACCESSIBILITY: 3, RETURN_TYPE: 4 },
    Accessibility: { DEVICE_FIRST_UNLOCKED: 1 }, ReturnType: { ALL: 1 },
    query: async attrs => assetSecrets.has(aliasOf(attrs)) ? [new Map([[2, Uint8Array.from(assetSecrets.get(aliasOf(attrs)))]])]: [],
    add: async attrs => { secret = Uint8Array.from(attrs.get(2)); assetSecrets.set(aliasOf(attrs), secret); },
    remove: async attrs => { assetSecrets.delete(aliasOf(attrs)); },
  };
  let unlinkBlocked = false;
  const nativeFs = {
    OpenMode: { READ_WRITE: 1, CREATE: 2, TRUNC: 4 },
    accessSync: name => files.has(name), readTextSync: name => files.get(name),
    openSync: name => ({ fd: name }), fsyncSync: () => {}, closeSync: () => {},
    writeSync: (name, data) => { files.set(name, Buffer.from(data).toString()); return data.byteLength; },
    renameSync: (from, to) => { files.set(to, files.get(from)); files.delete(from); },
    unlinkSync: name => { if (unlinkBlocked) throw new Error('injected file removal failure'); files.delete(name); },
  };
  const { createCipheriv, createDecipheriv, randomBytes } = require('node:crypto');
  const crypto = {
    CryptoMode: { ENCRYPT_MODE: 1, DECRYPT_MODE: 2 },
    createRandom: () => ({ generateRandom: async size => ({ data: Uint8Array.from(randomBytes(size)) }) }),
    createSymKeyGenerator: () => ({ convertKey: async ({ data }) => ({ bytes: Buffer.from(data), clearMem() {} }) }),
    createCipher() {
      let cipher, mode;
      return {
        async init(value, key, params) {
          mode = value;
          const makeCipher = mode === 1 ? createCipheriv : createDecipheriv;
          cipher = makeCipher('aes-256-gcm', key.bytes, params.iv.data);
          cipher.setAAD(params.aad.data);
          if (mode === 2) cipher.setAuthTag(params.authTag.data);
        },
        async doFinal({ data }) {
          const bytes = [cipher.update(data), cipher.final()];
          if (mode === 1) bytes.push(cipher.getAuthTag());
          return { data: Buffer.concat(bytes) };
        },
      };
    },
  };
  const util = {
    TextEncoder: class extends TextEncoder { encodeInto(text) { return this.encode(text); } },
    TextDecoder: class extends TextDecoder { decodeToString(data) { return this.decode(data); } },
    Base64Helper: class {
      encodeToStringSync(data) { return Buffer.from(data).toString('base64'); }
      decodeSync(text) { return Buffer.from(text, 'base64'); }
    },
  };
  const native = { '@ohos.file.fs': nativeFs, '@ohos.security.cryptoFramework': crypto,
    '@ohos.security.asset': asset, '@ohos.util': util };
  const code = fs.readFileSync(path.join(source, '../platform/SecureCredentials.ets'), 'utf8');
  const compiled = ts.transpileModule(code, { compilerOptions: { module: ts.ModuleKind.CommonJS,
    target: ts.ScriptTarget.ES2020 }, fileName: 'SecureCredentials.ts' }).outputText;
  const exports = {};
  new Function('exports', 'require', compiled)(exports, name => ({ default: native[name] }));
  const credentials = new exports.SecureCredentials();
  credentials.configure('/test');
  assert.equal(await credentials.read(), '');
  assert.equal(secret, undefined);
  await credentials.write('{"username":"new-session"}');
  assert.equal(secret.length, 32);
  assert.equal(files.get(sessionPath).includes('new-session'), false);
  assert.equal(await credentials.read(), '{"username":"new-session"}');
  const cloud = new exports.SecureCredentials('cloud-account');
  cloud.configure('/test');
  assert.equal(await cloud.read(), '');
  await cloud.write('{"accessToken":"cloud-issued-token"}');
  assert.equal(await cloud.read(), '{"accessToken":"cloud-issued-token"}');
  assert.equal(files.get('/test/cloud-account-v2.enc').includes('cloud-issued-token'), false);
  assert.equal(await credentials.read(), '{"username":"new-session"}');
  assert.notDeepEqual(assetSecrets.get('wordpress.credentials.key.v2'), assetSecrets.get('wordpress.cloud-account.key.v2'));
  // Even substituting the key cannot make the other namespace's ciphertext valid.
  files.set('/test/cloud-account-v2.enc', files.get(sessionPath));
  assetSecrets.set('wordpress.cloud-account.key.v2', assetSecrets.get('wordpress.credentials.key.v2'));
  await assert.rejects(cloud.read());
  await cloud.clear();
  assert.equal(await cloud.read(), '');
  assert.equal(files.has('/test/cloud-account-v2.enc'), false);
  assert.equal(assetSecrets.has('wordpress.cloud-account.key.v2'), false);
  assert.equal(await credentials.read(), '{"username":"new-session"}');
  await cloud.write('{"accessToken":"token-before-disk-failure"}');
  unlinkBlocked = true;
  await assert.rejects(cloud.clear(), /fully cleared/);
  assert.equal(files.has('/test/cloud-account-v2.enc'), true);
  assert.equal(await cloud.read(), ''); // The removed Asset key prevents restoring the old token.
  assert.equal(await credentials.read(), '{"username":"new-session"}');
  unlinkBlocked = false;
  await cloud.clear();
  assert.equal(files.has('/test/cloud-account-v2.enc'), false);
  assert.throws(() => new exports.SecureCredentials('../escape'), /Invalid secure storage purpose/);
});

test('drafts detect remote content changes at the same modification time', () => {
  const { newPost, postChangedOnSite, postRevision } = load('Content');
  const site = { ...newPost('post'), modified: '20261216T12:00:00Z', content: 'Published text', categoryIds: [9, 2] };
  const local = { ...site, content: 'Local edits', siteRevision: postRevision(site) };
  assert.equal(postChangedOnSite(local, { ...site, categoryIds: [2, 9] }), false);
  assert.equal(postChangedOnSite(local, { ...site, content: 'Concurrent edit' }), true);
  const legacyDraft = { ...local, siteRevision: undefined };
  assert.equal(postChangedOnSite(legacyDraft, site), false);
  assert.equal(postChangedOnSite(legacyDraft, { ...site, modified: '20261216T12:00:01Z' }), true);
});

test('scheduled content keeps the selected UTC instant on XML-RPC and can be published now', () => {
  const { newPost, postContent, postModel } = load('Content');
  const now = Date.parse('2026-12-15T08:00:00Z');
  const scheduledAt = Date.parse('2026-12-16T14:35:00Z');
  const page = { ...newPost('page'), scheduledAt };
  const sent = postContent(page, 'future', now);
  assert.equal(sent.post_status, 'future');
  assert.equal(sent.post_date_gmt.value, '20261216T14:35:00Z');
  const saved = postModel({ post_type: 'page', post_status: 'future', post_date_gmt: sent.post_date_gmt });
  assert.equal(saved.scheduledAt, scheduledAt);
  const tomorrow = new Date(Date.now() + 24 * 60 * 60 * 1000);
  assert.equal(postModel({ post_status: 'publish', post_date_gmt: tomorrow.toISOString().slice(0,19) + 'Z' }).status, 'future');
  assert.equal(postContent(saved, 'publish', now).post_date_gmt.value, '20261215T08:00:00Z');
  assert.throws(() => postContent({ ...page, scheduledAt: now + 59_000 }, 'future', now), /one minute/);
  assert.equal(postContent({ ...page, status: 'publish' }, 'publish', now).post_date_gmt, undefined);
});

test('page copies keep independent local drafts without replacing the pre-existing new page', async () => {
  const { Drafts } = load('Drafts');
  const { newPost, copyPageDraft, postContent } = load('Content');
  let stored = '';
  const storage = { read: async () => stored, write: async value => { stored = value; } };
  const drafts = new Drafts(storage);
  const original = { ...newPost('page'), title: 'Source', content: '<p>source</p>', id: '42', status: 'publish', categoryIds: [9] };
  await drafts.save('editor', 'site-a', { ...newPost('page'), title: 'Unfinished before copy' });
  const first = copyPageDraft(original, 'copy-a');
  const second = copyPageDraft(original, 'copy-b');
  first.title = 'First local copy';
  await drafts.save('editor', 'site-a', first);
  await drafts.save('editor', 'site-a', second);
  const reopened = new Drafts(storage);
  await reopened.open();
  assert.deepEqual(reopened.localCopies('editor', 'site-a', 'page').map(page => page.title), ['First local copy', 'Source']);
  assert.equal(reopened.get('editor', 'site-a', '', 'page').post.title, 'Unfinished before copy');
  assert.deepEqual(reopened.localCopies('editor', 'site-b', 'page'), []);
  assert.deepEqual(postContent(second, 'draft').terms, { category: [9] });
  await reopened.remove('editor', 'site-a', 'copy-a', 'page');
  assert.deepEqual(reopened.localCopies('editor', 'site-a', 'page').map(page => page.localDraftKey), ['copy-b']);
});

test('published page hierarchy keeps ancestors ahead of descendants and tolerates cyclic server rows', () => {
  const { pageHierarchy } = load('PageHierarchy');
  const hierarchy = pageHierarchy([
    { id: '3', parentId: '2' }, { id: '2', parentId: '1' }, { id: '1', parentId: '0' },
    { id: '6', parentId: '7' }, { id: '7', parentId: '6' }, { id: '8', parentId: '99' },
  ]);
  assert.deepEqual(hierarchy.pages.map(page => page.id), ['1', '2', '3', '8', '6', '7']);
  assert.deepEqual(hierarchy.depths, { '1': 0, '2': 1, '3': 2, '8': 0, '6': 0, '7': 1 });
});

test('Jetpack connection distinguishes absent plugin, disconnected user, and authentication failure', () => {
  const { jetpackConnection } = load('Jetpack');
  const reply = (status, data) => ({ status, body: JSON.stringify(data) });
  assert.equal(jetpackConnection(reply(404, { code: 'rest_no_route' })).available, false);
  assert.deepEqual(jetpackConnection(reply(200, { currentUser: { isConnected: false, isMaster: true } })),
    { available: true, connected: false, owner: false, account: '' });
  assert.deepEqual(jetpackConnection(reply(200, { currentUser: {
    isConnected: true, isMaster: true, wpcomUser: { display_name: ' ', login: 'site-owner' }
  } })), { available: true, connected: true, owner: true, account: 'site-owner' });
  assert.throws(() => jetpackConnection(reply(401, { code: 'rest_forbidden' })), /HTTP 401/);
  assert.throws(() => jetpackConnection(reply(200, { currentUser: {} })), /invalid Jetpack/);
});

test('a delayed REST authorization error cannot replay a write on a newly selected site', async () => {
  const exports = {};
  let release, markStarted;
  const started = new Promise(resolve => { markStarted = resolve; });
  const pending = new Promise(resolve => { release = resolve; });
  const writes = [];
  class TestHttp {
    async exchange(url, method) {
      if (method === 'POST') {
        writes.push(url);
        markStarted();
        return pending;
      }
      return { status: 200, body: 'new-site' };
    }
  }
  const runtime = fs.readFileSync(path.join(source, '../app/Runtime.ets'), 'utf8');
  const compiled = ts.transpileModule(runtime, {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 },
    fileName: 'Runtime.ts'
  }).outputText;
  new Function('exports', 'require', compiled)(exports, dep => {
    if (dep.startsWith('../core/')) return load(dep.split('/').pop());
    if (dep.endsWith('/WordPressHttp')) return { WordPressHttp: TestHttp };
    if (dep.endsWith('/SecureCredentials')) return { SecureCredentials: class {} };
    return {};
  });
  const { Runtime } = exports;
  const { applicationPasswordSession } = load('SiteRest');
  Runtime.credentials = { username: 'test', password: 'fixture' };
  const select = host => Runtime.select({ id: '1', url: `https://${host}.test`, endpoint: `https://${host}.test/xmlrpc.php` });
  select('old');
  Runtime.rest = applicationPasswordSession('https://old.test', 'test', 'fixture');
  const write = Runtime.siteRest('/wp/v2/posts', { method: 'POST', body: '{}' });
  const rejection = assert.rejects(write, /selected site or account changed/);
  await started;
  select('new');
  Runtime.rest = applicationPasswordSession('https://new.test', 'test', 'fixture');
  release({ status: 403, body: '{}' });
  await rejection;
  assert.equal(writes.length, 1);
  assert.equal(new URL(writes[0]).hostname, 'old.test');
  assert.equal((await Runtime.siteRest('/wp/v2/users/me')).body, 'new-site');
});

test('editor REST requests work without rewrite rules and remain bound to the selected site',()=>{
 const {siteRestUrl}=load('SiteRest'),site='https://example.test/blog/';
 assert.equal(siteRestUrl(site,'/wp/v2/types?context=view'),site+'index.php?rest_route=%2Fwp%2Fv2%2Ftypes&context=view');
 assert.equal(siteRestUrl(site,'',site+'wp-json/wp/v2/media/5'),siteRestUrl(site,'/wp/v2/media/5'));
 assert.equal(siteRestUrl(site,'',site+'index.php?rest_route=%2Fwp%2Fv2%2Fsearch&search=red%20moon'),siteRestUrl(site,'/wp/v2/search?search=red%20moon'));
 for(const bad of ['//elsewhere.test/a','/wp/../private','/wp/%2e%2e/private','/wp/%5cprivate','/wp/x#hidden'])assert.throws(()=>siteRestUrl(site,bad));
 for(const bad of ['https://example.test/other/wp-json/wp/v2/types','https://elsewhere.test/blog/wp-json/wp/v2/types','https://example.test/blog/wp-json.evil/wp/v2/types'])assert.throws(()=>siteRestUrl(site,'',bad));
});
test('cookie jar merge and FluxC-style REST nonce login stay on the selected site',async()=>{
 const {mergeCookies,encodeForm,requestRestNonce,authenticatedSiteRest,applicationPasswordSession}=load('SiteRest');
 assert.equal(mergeCookies('a=1',['b=2; Path=/','a=3; HttpOnly']),'a=3; b=2');
 assert.equal(encodeForm({log:'u',pwd:'p&1'}),'log=u&pwd=p%261');
 const calls=[];
 const transport={exchange:async(url,method,headers,body)=>{calls.push({url,method,headers,body});
  if(url.endsWith('/wp-login.php'))return {status:302,body:'',location:'https://example.test/blog/wp-admin/admin-ajax.php?action=rest-nonce',cookies:['wordpress_logged_in_x=alice; Path=/blog']};
  if(url.includes('action=rest-nonce'))return {status:200,body:'abc123Nonce',cookies:['wordpress_x=session; Path=/blog']};
  if(url.includes('rest_route=%2Fwp%2Fv2%2Fusers%2Fme')){assert.equal(headers['X-WP-Nonce'],'abc123Nonce');assert.match(headers.Cookie,/wordpress_logged_in_x=alice/);return {status:200,body:'{"id":1,"slug":"alice"}'};}
  throw new Error('unexpected '+url);
 }};
 const session=await requestRestNonce(transport,'https://example.test/blog','alice','secret');
 assert.equal(session.nonce,'abc123Nonce');assert.match(session.cookie,/wordpress_logged_in_x=alice/);assert.equal(calls[0].method,'POST');assert.match(calls[0].body,/pwd=secret/);
 const me=await authenticatedSiteRest(transport,session,'/wp/v2/users/me');assert.equal(JSON.parse(me.body).slug,'alice');
 await assert.rejects(requestRestNonce({exchange:async()=>({status:200,body:'<div id="login_error">bad</div>',cookies:[]})},'https://example.test/blog','alice','bad'),/refused these credentials/);
 await assert.rejects(requestRestNonce({exchange:async()=>({status:302,body:'',location:'https://evil.test/nonce',cookies:[]})},'https://example.test/blog','alice','secret'),/outside the selected site/);
 const basic=applicationPasswordSession('https://example.test/blog','alice','abcd efgh ijkl mnop');
 assert.match(basic.authorization,/^Basic /);assert.equal(basic.nonce,'');
 const basicTransport={exchange:async(url,method,headers)=>{assert.match(headers.Authorization,/^Basic /);assert.equal(headers['X-WP-Nonce'],undefined);return {status:200,body:'{"slug":"alice"}'};}};
 assert.equal(JSON.parse((await authenticatedSiteRest(basicTransport,basic,'/wp/v2/users/me')).body).slug,'alice');
});

test('site discovery validates pinned methods and resolves real RSD links without sending credentials',async()=>{
 const {discoverSite,requiredMethods,siteAddress,discoveryUrl}=load('Discovery');const result=response('<array><data>'+requiredMethods.map(name=>'<value><string>'+name+'</string></value>').join('')+'</data></array>');const requests=[];
 const transport={request:async(url,body)=>{requests.push({url,body});return {status:url==='https://example.test/engine/xmlrpc.php?tenant=1'?200:404,body:result};},get:async url=>({status:200,body:url.endsWith('/service?rsd')?'<rsd><service><apis><api apiLink="../engine/xmlrpc.php?tenant=1" name="WordPress" /></apis></service></rsd>':'<html><link href="/service?rsd" type="application/rsd+xml" rel="EditURI"></html>'})};
 assert.equal((await discoverSite(transport,'https://example.test/blog')).endpoint,'https://example.test/engine/xmlrpc.php?tenant=1');assert.ok(requests.every(x=>x.body.includes('system.listMethods')&&!x.body.includes('password')));
 assert.equal(siteAddress(' example.test/wp-admin/ '),'https://example.test');assert.equal(discoveryUrl('https://example.test/a/rsd','../xmlrpc.php?x=1&amp;y=2'),'https://example.test/xmlrpc.php?x=1&y=2');assert.throws(()=>discoveryUrl('https://example.test','http://example.test'),/insecure/);assert.throws(()=>discoveryUrl('https://example.test','javascript:x'),/Unsupported/);
 assert.equal(siteEndpoint('https://example.test/xmlrpc.php?tenant=1'),'https://example.test/xmlrpc.php?tenant=1');
});

test('local drafts survive restart without crossing accounts or sites, serialize writes and retain state on disk failure',async()=>{
 const {Drafts}=load('Drafts'),{newPost}=load('Content');let text='',fail=false;const storage={read:async()=>text,write:async value=>{if(fail)throw new Error('disk full');text=value;}};const drafts=new Drafts(storage,()=>1);await drafts.open();const post={...newPost('post'),title:'Local',content:'<p>Unpublished</p>'};
 await Promise.all([drafts.save('alice','site1',post),drafts.save('bob','site1',{...post,title:'Bob'}),drafts.save('alice','site2',{...post,title:'Other site'})]);const reopened=new Drafts(storage);await reopened.open();assert.equal(reopened.get('alice','site1','','post').post.title,'Local');assert.equal(reopened.get('bob','site1','','post').post.title,'Bob');
 fail=true;await assert.rejects(reopened.save('alice','site1',{...post,title:'Uncommitted'}),/disk full/);assert.equal(reopened.get('alice','site1','','post').post.title,'Local');fail=false;await reopened.remove('alice','site1','','post');assert.equal(reopened.get('alice','site1','','post'),null);assert.ok(reopened.get('alice','site2','','post'));await reopened.clear('alice');assert.equal(reopened.get('alice','site2','','post'),null);assert.ok(reopened.get('bob','site1','','post'));
});
test('XML-RPC decodes nested WordPress values and preserves HTML, Unicode and large IDs',()=>{
 const value=rpcResponse(response('<struct><member><name>content</name><value><string>&lt;p&gt;😀 &amp;amp; &#x4e2d;&lt;/p&gt;</string></value></member><member><name>items</name><value><array><data><value><i8>9223372036854775807</i8></value><value><boolean>1</boolean></value><value><nil/></value><value><dateTime.iso8601>20261210T12:00:00</dateTime.iso8601></value><value><base64>aGk=</base64></value></data></array></value></member></struct>'));
 assert.equal(value.content,'<p>😀 &amp; 中</p>');assert.equal(value.items[0],'9223372036854775807');assert.equal(value.items[1],true);assert.equal(value.items[2],null);assert.ok(value.items[3] instanceof RpcDate);assert.equal(value.items[4].data,'aGk=');
 assert.equal(rpcResponse(response('<string><![CDATA[<p>raw & safe</p>]]></string>')),'<p>raw & safe</p>');
});
test('XML-RPC refuses entities, malformed trees, duplicate keys and invalid scalar values',()=>{
 for(const xml of ['<!DOCTYPE x [<!ENTITY x SYSTEM "file:///private">]>'+response('<string>&x;</string>'),response('<boolean>yes</boolean>'),response('<double>Infinity</double>'),response('<int>2x</int>'),response('<base64>invalid!</base64>'),response('<array><data><i4>2</i4></data></array>'),response('<string>x</int>'),response('<string>&unknown;</string>'),response('<struct><member><name>x</name><value>1</value></member><member><name>x</name><value>2</value></member></struct>')])assert.throws(()=>rpcResponse(xml));
 const value=rpcResponse(response('<struct><member><name>__proto__</name><value><string>safe</string></value></member></struct>'));assert.equal(Object.getPrototypeOf(value),null);assert.equal(value.__proto__,'safe');
});
test('XML-RPC faults remain typed errors and request credentials are escaped only inside body',()=>{
 assert.throws(()=>rpcResponse('<methodResponse><fault><value><struct><member><name>faultCode</name><value><int>403</int></value></member><member><name>faultString</name><value><string>Denied &amp; retry</string></value></member></struct></value></fault></methodResponse>'),error=>error instanceof RpcFault&&error.code===403&&error.message==='Denied & retry');
 const xml=rpcRequest('wp.newPost',['u&<','p"\'',[true,2147483648,new RpcBinary('aGk='),new RpcDate('20261210T12:00:00')],{rpcType:'base64',data:'ordinary fields'}]);assert.match(xml,/u&amp;&lt;/);assert.match(xml,/<string>2147483648<\/string>/);assert.match(xml,/<base64>aGk=<\/base64>/);assert.match(xml,/<name>rpcType<\/name>/);assert.throws(()=>rpcRequest('bad<method',[]));assert.throws(()=>rpcRequest('wp.test',[NaN]));
});
test('site endpoint validation and failed HTTP responses do not masquerade as a site list',async()=>{
 assert.equal(siteEndpoint('https://example.test/blog/'),'https://example.test/blog/xmlrpc.php');assert.equal(siteEndpoint('http://127.0.0.1:18767/blog/xmlrpc.php'),'http://127.0.0.1:18767/blog/xmlrpc.php');for(const invalid of ['javascript:alert(1)','https://user:pass@example.test','https://example.test/#x'])assert.throws(()=>siteEndpoint(invalid));
 const api=new WordPress({request:async()=>({status:403,body:'denied'})},{endpoint:'https://example.test',username:'u',password:'p'});await assert.rejects(api.sites(),/HTTP 403/);
});


test('XML-RPC media derives MIME from the file URL and preserves attachment metadata',()=>{
 const {mediaModel,mediaUpdate}=load('Content'),{RpcDate}=load('XmlRpc');
 const item=mediaModel({attachment_id:'42',link:'https://example.test/photo.PNG?token=public',title:'Captioned photo',caption:'中文 caption',description:'Long description',parent:'9',date_created_gmt:new RpcDate('20261211T01:00:00'),metadata:{width:640,height:480,sizes:{thumbnail:{file:'photo-150x150.png',width:150,height:150,'mime-type':'image/png'},medium:{file:'photo-300x225.png',width:300,height:225,'mime-type':'image/png'}}}});
 assert.equal(item.mime,'image/png');assert.equal(item.width,640);assert.equal(item.height,480);assert.equal(item.parent,'9');assert.equal(item.created,'20261211T01:00:00');
 assert.equal(item.sizes.length,2);assert.equal(item.sizes[0].name,'medium');assert.equal(item.sizes[0].url,'https://example.test/photo-300x225.png');assert.equal(item.sizes[1].name,'thumbnail');
 assert.deepEqual(mediaUpdate(item),{post_title:'Captioned photo',post_content:'Long description',post_excerpt:'中文 caption'});
 assert.equal(mediaModel({link:'https://example.test/sample.mp3'}).mime,'audio/mpeg');assert.equal(mediaModel({metadata:false}).width,0);assert.deepEqual(mediaModel({metadata:false}).sizes,[]);
});
test('media pagination rejects invalid offsets and MIME parameters before making requests',async()=>{
 const {WordPress}=load('WordPress');let count=0;const api=new WordPress({request:async()=>{count++;throw new Error('Unexpected request');}},{endpoint:'https://example.test',username:'alice',password:'test'});
 await assert.rejects(()=>api.media('1',-1),/offset/);await assert.rejects(()=>api.media('1',1.5),/offset/);await assert.rejects(()=>api.media('1',0,'image<bad>'),/media type/);assert.equal(count,0);
});
test('media uploads recognize the pinned self-hosted document and video formats',()=>{
 const {mediaMime}=load('Content');
 const formats={
   DOC:'application/msword', DOCX:'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
   PPS:'application/vnd.ms-powerpoint', PPTX:'application/vnd.openxmlformats-officedocument.presentationml.presentation',
   PPSX:'application/vnd.openxmlformats-officedocument.presentationml.slideshow',
   ODT:'application/vnd.oasis.opendocument.text', XLS:'application/vnd.ms-excel',
   XLSX:'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', KEY:'application/keynote', ZIP:'application/zip',
   M4V:'video/mp4', WMV:'video/x-ms-wmv', AVI:'video/avi', MPG:'video/mpeg', OGV:'video/ogg', '3G2':'video/3gpp2',
 };
 for(const [extension,mime] of Object.entries(formats))assert.equal(mediaMime('example.'+extension),mime);
 assert.equal(mediaMime('example.constructor'),'');
 assert.equal(mediaMime('example.unknown'),'');
});
test('background upload persists selected files atomically with distinct IDs even within one millisecond',async()=>{
 const {UploadQueue}=load('UploadQueue');
 const image='iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jwioAAAAASUVORK5CYII=';
 const text=Buffer.from('selected document').toString('base64');
 let stored='';const queue=new UploadQueue({read:async()=>stored,write:async(value)=>{stored=value;}},()=>1700000000000);
 await queue.open();
 const site='https://example.test/xmlrpc.php#1';
 const other='https://example.test/xmlrpc.php#2';
 const files=[{name:'pixel.png',mime:'image/png',base64:image},{name:'document.txt',mime:'text/plain',base64:text}];
 const [[item, document], third]=await Promise.all([queue.enqueueBatch('alice',site,files),queue.enqueue('alice',other,'pixel.png','image/png',image)]);
 assert.equal(new Set([item.id,document.id,third.id]).size,3);
 assert.equal(item.status,'queued');assert.equal(queue.pendingFor('alice',site).length,2);
 assert.deepEqual(queue.pendingFor('alice',other).map(row=>row.id),[third.id]);
 const next=queue.nextPending('alice',site);
 assert.equal(next.id,item.id);
 next.status='failed';
 assert.equal(queue.nextPending('alice',site).status,'queued');
 assert.equal(queue.nextPending('bob',site),undefined);
 await queue.mark(item.id,'uploading');await queue.mark(item.id,'complete','99');
 assert.equal(queue.nextPending('alice',site).id,document.id);
 assert.equal(queue.nextPending('alice',other).id,third.id);
 const done=queue.list('alice',site)[0];
 assert.equal(done.status,'complete');assert.equal(done.mediaId,'99');assert.equal(done.base64,'');
 assert.equal(JSON.parse(stored).uploads[0].mediaId,'99');
 assert.throws(()=>queue.enqueueBatch('alice',site,[files[0],{name:'x.bin',mime:'bad',base64:image}]),/media type/);
 assert.equal(queue.list('alice',site).length,2);
 await queue.clear('alice');
 await queue.mark(document.id,'complete','101','',true);
 assert.deepEqual(queue.list('alice',site),[]);
});

test('restart preserves queued media and exposes interrupted or failed media for explicit retry',async()=>{
 const {UploadQueue}=load('UploadQueue');
 const storage={value:'',async read(){return this.value;},async write(value){this.value=value;}};
 const site='https://example.test/xmlrpc.php#1';
 const queue=new UploadQueue(storage);
 const [running,pending]=await queue.enqueueBatch('alice',site,[
   {name:'sent.txt',mime:'text/plain',base64:'c2VudA=='}, {name:'queued.txt',mime:'text/plain',base64:'cXVldWVk'},
 ]);
 await queue.mark(running.id,'uploading');
 const restored=new UploadQueue(storage);await restored.open();
 assert.deepEqual(restored.pendingFor('alice',site).map(item=>item.id),[pending.id]);
 assert.equal(restored.canRetry('alice',site),true);
 assert.equal(restored.canRetry('bob',site),false);
 const interrupted=JSON.parse(storage.value).uploads.find(item=>item.id===running.id);
 assert.match(interrupted.error,/before confirmation/);
 assert.equal(interrupted.base64,'c2VudA==');
 await restored.retryFailed('alice',site);
 assert.deepEqual(restored.pendingFor('alice',site).map(item=>item.id),[running.id,pending.id]);
 await restored.mark(running.id,'failed','','Connection timed out');
 assert.equal(restored.canRetry('alice',site),true);
 await restored.mark(running.id,'complete','41');
 assert.equal(restored.canRetry('alice',site),false);
 assert.equal(restored.list('alice',site)[0].base64,'');
});


test('account domains preserve the Cloud response and filter every original search field', () => {
  const { decodeAccountDomains, filterAccountDomains } = load('DomainDirectory');
  const reply = { status: 200, body: JSON.stringify({ domains: [
    { domain: 'alpha.example', blog_name: 'First Blog', site_slug: 'original-site', domain_status: { status: 'Expiring' }, expiry: '2026-12-19T03:00:00Z' },
    { domain: 'beta.example', blog_name: 'Second Blog', domain_status: null },
  ] }) };
  const domains = decodeAccountDomains(reply);
  assert.equal(domains[0].expiry, '2026-12-19T03:00:00Z');
  assert.equal(domains[1].status, '');
  for (const query of [' ALPHA ', 'FIRST BLOG', 'original-site', 'Expiring']) {
    assert.deepEqual(filterAccountDomains(domains, query).map(domain => domain.domain), ['alpha.example']);
  }
  assert.deepEqual(filterAccountDomains(domains, 'no match'), []);
  assert.deepEqual(filterAccountDomains(domains, '  '), domains);
  assert.deepEqual(filterAccountDomains(domains, 'ORIGINAL-SITE', true), [domains[0]]);
  assert.deepEqual(filterAccountDomains(domains, ' ALPHA ', true), []);
  assert.deepEqual(filterAccountDomains(domains, 'FIRST BLOG', true), []);
  assert.deepEqual(filterAccountDomains(domains, 'Expiring', true), []);
  assert.deepEqual(decodeAccountDomains({ status: 200, body: '{"domains":[]}' }), []);
  for (const body of ['null', '[]', '12', '{"domains":{}}', '{"domains":[null]}']) {
    assert.throws(() => decodeAccountDomains({ status: 200, body }), /invalid domain/);
  }
  assert.throws(() => decodeAccountDomains({ status: 503, body: '{"domains":[]}' }), /503/);
});


test('domain suggestions debounce input and discard superseded results while preserving catalog pricing', async () => {
  const { DomainSearch } = load('DomainSearch');
  const events = [];
  const requests = [];
  const pending = new Map();
  const delay = ms => new Promise(resolve => setTimeout(resolve, ms));
  const waitUntil = async predicate => {
    for (let tries = 0; tries < 100; tries++) {
      if (predicate()) return;
      await delay(10);
    }
    assert.fail('Expected domain search update did not arrive');
  };
  const search = new DomainSearch(route => {
    requests.push(route);
    if (route === '/products?type=domains') {
      return Promise.resolve({status: 200, body: JSON.stringify({ item: {product_id: 3, combined_sale_cost_display: '$5'} })});
    }
    const query = new URLSearchParams(route.split('?')[1]).get('query');
    return new Promise(resolve => pending.set(query, resolve));
  }, event => events.push(event));
  search.setQuery('discarded');
  search.setQuery(' old ');
  await waitUntil(() => pending.has('old'));
  search.setQuery('new & paid');
  await waitUntil(() => pending.has('new & paid'));
  assert.match(requests.at(-1), /query=new%20%26%20paid&quantity=20&only_wordpressdotcom=false&include_wordpressdotcom=false&include_dotblogsubdomain=false$/);
  pending.get('new & paid')({status: 200, body: JSON.stringify([
    {domain_name: 'secondary.example', product_id: 9, relevance: 2, is_free: false, cost: '$7'},
    {domain_name: 'discard.free', product_id: 2, relevance: 10, is_free: true, cost: '$0'},
    {domain_name: 'primary.example', product_id: 3, relevance: 6, is_free: false, cost: '$12', supports_privacy: true},
  ])});
  await waitUntil(() => events.at(-1).state === 'loaded');
  const accepted = events.at(-1);
  assert.deepEqual(accepted.proposals.map(row => row.domain), ['primary.example', 'secondary.example']);
  assert.deepEqual(accepted.proposals[0], {domain: 'primary.example', productId: 3, salePrice: '$5', price: '$12', supportsPrivacy: true});
  pending.get('old')({status: 503, body: '{}'});
  await delay(20);
  assert.equal(events.at(-1), accepted);
  search.setQuery(' ');
  assert.equal(events.at(-1).state, 'idle');
  assert.equal(requests.length, 3);
  search.cancel();
});


test('domain details contain only HTTPS edits for the selected domain and route other origins out', () => {
  const { domainDetailsUrl, domainNavigation } = load('DomainNavigation');
  const domain = { domain: 'ALPHA.example', siteSlug: 'alpha-site', type: 'registration' };
  const base = 'https://wordpress.com/domains/manage/all/alpha.example/';
  assert.equal(domainDetailsUrl(domain), base + 'edit/alpha-site');
  assert.equal(domainDetailsUrl({...domain, type: 'transfer'}), base + 'transfer/in/alpha-site');
  assert.equal(domainDetailsUrl({...domain, type: 'redirect'}), base + 'redirect/alpha-site');
  assert.equal(domainDetailsUrl({...domain, domain: 'alpha.example/../other'}), '');
  assert.equal(domainDetailsUrl({...domain, siteSlug: '..'}), '');
  assert.equal(domainNavigation(base + 'edit/contact?source=app#contact', domain.domain), 'contained');
  assert.equal(domainNavigation(base + 'transfer/in/alpha-site', domain.domain), 'external');
  assert.equal(domainNavigation(base.replace('alpha.example', 'other.example') + 'edit/contact', domain.domain), 'external');
  assert.equal(domainNavigation(base.replace('wordpress.com', 'wordpress.com.example') + 'edit/contact', domain.domain), 'external');
  for (const address of [
    base.replace('https:', 'http:') + 'edit/contact', base.replace('wordpress.com', 'wordpress.com@other.example') + 'edit/contact',
    base + 'edit/../other', base + 'edit/%2E%2E/other', base + 'edit/%252e%252e/other',
    base + 'edit/encoded%2fpath', base + 'edit/%0a', 'file:///tmp/x', 'javascript:alert(1)',
  ]) assert.equal(domainNavigation(address, domain.domain), 'blocked', address);
});


test('domain checkout requires the chosen product, site and verified outcome', () => {
  const { domainCartRequest, checkedDomainCart, domainCheckoutReturn, checkedCheckoutOutcome } = load('DomainPurchase');
  const choice = { domain: 'paid.example', productId: 8, supportsPrivacy: true };
  const noSite = domainCartRequest(choice, null);
  assert.equal(noSite.route, '/me/shopping-cart/no-site');
  assert.equal(noSite.checkoutUrl, 'https://wordpress.com/checkout/no-site?isDomainOnly=1');
  assert.deepEqual(JSON.parse(noSite.body), {temporary:false, products:[{product_id:8, meta:'paid.example', extra:{privacy:true}}]});
  const site = domainCartRequest(choice, {address:'my-site.example/install', id:735, offerPlans:false});
  assert.equal(site.route, '/me/shopping-cart/735');
  assert.equal(site.checkoutUrl, 'https://wordpress.com/checkout/my-site.example/install');
  assert.throws(() => domainCartRequest(choice, {address:'my-site.example', id:0, offerPlans:false}), /eligible/);
  assert.throws(() => domainCartRequest({...choice, domain:'paid.example/next'}, null), /proposal/);
  const reply = body => ({status:200,body:JSON.stringify(body)});
  const data = {blog_id:0, cart_key:'cart-1', products:[{product_id:8,meta:'paid.example'}]};
  const cart = checkedDomainCart(reply(data),choice,noSite);
  assert.throws(() => checkedDomainCart(reply({...data,cart_key:null}),choice,noSite), /does not match/);
  assert.throws(() => checkedDomainCart(reply({...data,blog_id:735}),choice,noSite), /does not match/);
  assert.throws(() => checkedDomainCart({status:503,body:'{}'},choice,noSite), /add the domain/);
  const success = 'https://wordpress.com/checkout/thank-you/?proof=test_proof_012345';
  assert.deepEqual(domainCheckoutReturn(success), {outcome:'completed', proof:'test_proof_012345'});
  const cancel = success.replace('thank-you', 'canceled');
  assert.deepEqual(domainCheckoutReturn(cancel), {outcome:'canceled', proof:'test_proof_012345'});
  assert.equal(domainCheckoutReturn(success.replace('wordpress.com','other.example')),null);
  assert.equal(domainCheckoutReturn(cancel.replace('wordpress.com','other.example')),null);
  assert.equal(domainCheckoutReturn(success+'&proof=overridden'),null);
  assert.equal(domainCheckoutReturn(cancel.replace('test_proof_012345','')),null);
  const result = {cart_key:'cart-1',domain:'paid.example',outcome:'completed'};
  assert.equal(checkedCheckoutOutcome(reply(result),cart,'completed'),'completed');
  assert.throws(() => checkedCheckoutOutcome(reply(result),cart,'canceled'), /does not match/);
  assert.throws(() => checkedCheckoutOutcome(reply({...result,domain:'other.example'}),cart,'completed'), /does not match/);
});

test('account site capabilities and hosting determine the domain and plan route', () => {
  const { domainPurchaseSites, domainCartRequest, PURCHASE_SITES_ROUTE } = load('DomainPurchase');
  const base = {ID:7, URL:'https://free.example/', visible:true, plan:{is_free:true}, capabilities:{manage_options:true}};
  const reply = rows => ({status:200, body: JSON.stringify({sites:rows})});
  const rows = domainPurchaseSites(reply([
    base, {...base, ID:8, jetpack_connection:true, options:{is_wpcom_atomic:true}},
    {...base, ID:9, jetpack_connection:true}, {...base, ID:10, plan:{is_free:false}},
    {...base, ID:11, options:{is_wpforteams_site:true}}, {...base, ID:12, capabilities:{manage_options:false}},
    {...base, ID:13, visible:false}, {...base, ID:14, URL:'https://free.example/../different'},
    {...base, ID:15, visible:undefined}, base,
  ]));
  assert.deepEqual(rows.map(row => [row.id,row.offerPlans]), [[7,true],[8,true],[9,false],[10,false],[11,false],[12,false]]);
  const request = domainCartRequest({domain:'test.example',productId:8,supportsPrivacy:true}, rows[0]);
  assert.equal(request.route, '/me/shopping-cart/7');
  assert.equal(request.checkoutUrl, 'https://wordpress.com/plans/yearly/free.example?domainAndPlanPackage=true&jetpackAppPlans=true');
  assert.match(PURCHASE_SITES_ROUTE, /^\/me\/sites\?fields=ID%2CURL/);
  assert.throws(() => domainPurchaseSites({status:503,body:'{}'}), /load sites/);
});

test('FluxCDispatcher registers modules, routes actions and emits domain change events', () => {
  const { FluxCDispatcher } = load('FluxCActions');
  const dispatcher = new FluxCDispatcher();
  dispatcher.registerModule('site', 'SITE');
  const seen = [];
  const offAction = dispatcher.subscribeAction('POST', (a) => seen.push(a.type));
  const offEvent = dispatcher.subscribeEvent('POST', (e) => seen.push(e.causeOfChange));
  dispatcher.dispatch({ domain: 'POST', type: 'UPDATE_POST', payloadJson: '{"id":1}', timestampMs: 100 });
  dispatcher.emitChange({ domain: 'POST', causeOfChange: 'UPDATE_POST', isError: false, affectedIds: ['1'] });
  offAction();
  offEvent();
  assert.deepEqual(seen, ['UPDATE_POST', 'UPDATE_POST']);
  assert.equal(dispatcher.registeredModules().length, 1);
});

test('FluxCModels and FluxCStore manage sites, accounts, posts repository and user flags', () => {
  const { createDefaultSiteModel, builtInPostTypes, defaultAccountModel } = load('FluxCModels');
  const { SiteStore, AccountStore, PostRepository, UserFlagsStore } = load('FluxCStore');
  const siteStore = new SiteStore();
  const saved = siteStore.upsertSite(createDefaultSiteModel('http://127.0.0.1:8080/', 'http://127.0.0.1:8080/xmlrpc.php', 'Local WP'));
  assert.equal(saved.localId, 1);
  assert.equal(siteStore.getByUrl('http://127.0.0.1:8080').name, 'Local WP');

  const acctStore = new AccountStore();
  acctStore.updateAccount({ ...defaultAccountModel('editor'), accessTokenPresent: true });
  assert.equal(acctStore.hasAccessToken(), true);
  acctStore.signOut();
  assert.equal(acctStore.hasAccessToken(), false);

  const repo = new PostRepository();
  repo.upsertPosts(1, [{ id: '42', title: 'Hello', content: '', excerpt: '', status: 'draft', type: 'post', link: '', modified: '' }]);
  assert.equal(repo.getByTypeAndStatuses(1, 'post', ['draft']).length, 1);
  assert.equal(builtInPostTypes().map((t) => t.name).join(','), 'post,page,attachment');

  const flags = new UserFlagsStore();
  flags.setFlag('new_stats_enabled', 'true', 5000);
  assert.equal(flags.getBoolean('new_stats_enabled'), true);
  assert.equal(flags.exportRecord().updatedAtMs, 5000);
});

test('FluxCEncryption and FluxCNetwork classify failures, redact secrets and normalize URLs', () => {
  const { validateEncryptedEnvelopeJson, redactSecretValue } = load('FluxCEncryption');
  const { classifyHttpFailure, normalizeBaseUrl } = load('FluxCNetwork');
  const meta = validateEncryptedEnvelopeJson(JSON.stringify({ schema: 2, iv: 'abc', ciphertext: 'xyz' }));
  assert.equal(meta.algorithm, 'AES-256-GCM');
  assert.equal(validateEncryptedEnvelopeJson('bad-json'), null);
  assert.equal(redactSecretValue('supersecret1234', 4), '****1234');

  assert.equal(classifyHttpFailure(401).kind, 'AUTHENTICATION_ERROR');
  assert.equal(classifyHttpFailure(429, '', '12').retryAfterMs, 12000);
  assert.equal(classifyHttpFailure(200, '<methodResponse><fault></fault></methodResponse>').kind, 'XMLRPC_ERROR');
  assert.equal(normalizeBaseUrl('example.com/blog/'), 'https://example.com/blog');
});

test('WordPressAuth tracks self-hosted discovery fallback and site picker state', () => {
  const { AccountAuthStateMachine, isLoopbackOrPrivateHost } = load('WordPressAuth');
  const machine = new AccountAuthStateMachine();
  assert.equal(isLoopbackOrPrivateHost('http://127.0.0.1:8080'), true);
  assert.equal(machine.submitSiteAddress('127.0.0.1:8080').step, 'selfhosted_credentials');
  assert.equal(machine.handleSiteInfoFallback('http://127.0.0.1:8080').isPrivateSelfHosted, true);
  assert.equal(machine.completeAuthentication('admin', 2).step, 'site_picker');
  assert.equal(machine.reset().step, 'site_address');
});

test('WordPressAppFoundation handles design tokens, deep links, text utils and outcomes', () => {
  const { wordPressPalette, parseWordPressDeepLink, UiStringUtils, successOutcome, failureOutcome } = load('WordPressAppFoundation');
  assert.equal(wordPressPalette(false).accentBlue, '#2271B1');
  assert.equal(wordPressPalette(true).background, '#101517');
  const link = parseWordPressDeepLink('wordpress://post?blogId=7&postId=99');
  assert.equal(link.kind, 'post');
  assert.equal(link.siteId, '7');
  assert.equal(link.postId, '99');
  assert.equal(UiStringUtils.truncate('abcdef', 4), 'abc…');
  assert.equal(UiStringUtils.slugifyTitle('Hello World!'), 'hello-world');
  assert.equal(successOutcome('ok').ok, true);
  assert.equal(failureOutcome('err').errorMessage, 'err');
});

test('WordPressMySiteAndMain builds admin/non-admin quick actions and UI state envelopes', () => {
  const { MainNavigationCoordinator, buildUiStateEnvelope } = load('WordPressMySiteAndMain');
  const nav = new MainNavigationCoordinator();
  assert.equal(nav.selectTab('READER'), 'READER');
  const adminState = nav.buildMySiteState('1', 'My Blog', 'https://example.com', true);
  assert.equal(adminState.quickActions.some((a) => a.id === 'mysite-plans'), true);
  const editorState = nav.buildMySiteState('2', 'Team Blog', 'https://team.example.com', false);
  assert.equal(editorState.quickActions.some((a) => a.id === 'mysite-plans'), false);
  assert.equal(buildUiStateEnvelope(false, true, '').phase, 'empty');
  assert.equal(buildUiStateEnvelope(false, false, 'boom').phase, 'error');
});

test('WordPressPagesAndWebView filters page drafts, formats storage quota and gates session headers', () => {
  const { PagesListViewModel, summarizeMediaStorage, createWPWebViewState, shouldAttachSessionAuthHeader } = load('WordPressPagesAndWebView');
  const vm = new PagesListViewModel();
  vm.setFilterIndex(1);
  vm.setSearchQuery('about');
  const filtered = vm.filterPages([
    { id: '1', title: 'About Us', content: '', excerpt: '', status: 'draft', type: 'page', link: '', modified: '' },
    { id: '2', title: 'Contact', content: '', excerpt: '', status: 'draft', type: 'page', link: '', modified: '' },
  ]);
  assert.equal(filtered.length, 1);
  const quota = summarizeMediaStorage(900 * 1024 * 1024, 1024 * 1024 * 1024);
  assert.equal(quota.nearLimit, true);
  assert.equal(createWPWebViewState('https://site.example/wp-admin').loading, true);
  assert.equal(shouldAttachSessionAuthHeader('https://site.example/wp-admin', 'https://site.example'), true);
  assert.equal(shouldAttachSessionAuthHeader('https://evil.example/steal', 'https://site.example'), false);
});

test('WordPressStatsAndPlans summarizes stats periods and marks current plan tier', () => {
  const { summarizeStatsPeriod, catalogPlans } = load('WordPressStatsAndPlans');
  const stats = summarizeStatsPeriod('DAYS', '2026-12-16', 150, 60, 12, 4);
  assert.equal(stats.viewsPerVisitor, 2.5);
  const plans = catalogPlans('business-bundle');
  assert.equal(plans.find((p) => p.slug === 'business-bundle').isCurrent, true);
  assert.equal(plans.find((p) => p.slug === 'free_plan').isCurrent, false);
});

test('WordPressPrefsAndSupport clamps app preferences and redacts sensitive support log tokens', () => {
  const { defaultWordPressAppPrefs, validateAppPrefs, buildSupportTicket } = load('WordPressPrefsAndSupport');
  const prefs = validateAppPrefs({ ...defaultWordPressAppPrefs(), imageUploadQuality: 150, maxImageUploadWidth: 100 });
  assert.equal(prefs.imageUploadQuality, 100);
  assert.equal(prefs.maxImageUploadWidth, 300);
  const ticket = buildSupportTicket('Help', 'Cannot upload', 'user@example.com', 'https://site.example', [
    'Authorization: Bearer secret-tok',
    'password=myPass123',
  ]);
  assert.equal(ticket.redactedLogs.includes('secret-tok'), false);
  assert.equal(ticket.redactedLogs.includes('myPass123'), false);
  assert.throws(() => buildSupportTicket('', 'msg', 'a@b.com', '', []), /subject and message/);
});

test('WordPressReaderAndEngagement filters feed tags, toggles likes and formats avatars', () => {
  const { ReaderFeedController, gravatarAvatarUrl, filterUserSuggestions } = load('WordPressReaderAndEngagement');
  const feed = new ReaderFeedController();
  feed.loadPosts([
    { blogId: 1, postId: 10, title: 'A', authorName: 'Ada', excerpt: '', tagSlug: 'tech', isLiked: false, isFollowed: false, numLikes: 2, numComments: 0, publishedIso: '' },
    { blogId: 1, postId: 11, title: 'B', authorName: 'Bob', excerpt: '', tagSlug: 'art', isLiked: false, isFollowed: false, numLikes: 0, numComments: 0, publishedIso: '' },
  ]);
  feed.setTag('tech');
  assert.equal(feed.filteredPosts().length, 1);
  assert.equal(feed.toggleLike(1, 10).numLikes, 3);
  feed.recordHistory('https://example.com/a', 'A', 5000);
  assert.equal(feed.recentHistory().length, 1);
  assert.equal(gravatarAvatarUrl('https://gravatar.com/avatar/abc?s=40', 128), 'https://gravatar.com/avatar/abc?s=128');
  assert.equal(filterUserSuggestions([{ name: 'Ada', login: 'ada', avatarUrl: '', preferredSizePx: 48 }], '@ad').length, 1);
});

test('WordPressNotificationsAndPush filters notes, toggles read and tracks worker intervals', () => {
  const { filterNotes, markNoteRead, PushAndWorkersCoordinator } = load('WordPressNotificationsAndPush');
  const notes = [
    { noteId: '1', type: 'comment', title: 'Comment', body: '', read: false, timestampMs: 100 },
    { noteId: '2', type: 'like', title: 'Like', body: '', read: true, timestampMs: 200 },
  ];
  assert.equal(filterNotes(notes, 'unread').length, 1);
  assert.equal(filterNotes(markNoteRead(notes, '1', true), 'unread').length, 0);
  const coord = new PushAndWorkersCoordinator();
  assert.equal(coord.registerDeviceToken('hms-wp-1'), true);
  assert.equal(coord.dueWorkers(1000).length, 3);
  coord.markWorkerRan('notification_cleanup', 1000);
  assert.equal(coord.dueWorkers(2000).length, 2);
});

test('WordPressSiteAdminAndPlugins handles rewind filter, roles, plugins, themes and publicize', () => {
  const { filterRewindableActivity, filterPeopleByRole, togglePluginActive, activateThemeById, togglePublicizeConnection } = load('WordPressSiteAdminAndPlugins');
  assert.equal(filterRewindableActivity([{ activityId: 'a', summary: '', text: '', actorName: '', actorRole: '', rewindable: true, publishedIso: '' }, { activityId: 'b', summary: '', text: '', actorName: '', actorRole: '', rewindable: false, publishedIso: '' }], true).length, 1);
  assert.equal(filterPeopleByRole([{ userId: 1, displayName: 'Ed', username: 'ed', role: 'editor' }], 'editor').length, 1);
  assert.equal(togglePluginActive([{ slug: 'akismet', name: 'Akismet', version: '5', isActive: false, isAutoUpdateEnabled: true }], 'akismet')[0].isActive, true);
  assert.equal(activateThemeById([{ themeId: 'twentytwentyfour', name: '2024', active: false, free: true }], 'twentytwentyfour')[0].active, true);
  assert.equal(togglePublicizeConnection([{ connectionId: 9, service: 'mastodon', externalName: '@wp', enabled: false }], 9)[0].enabled, true);
});

test('WordPressSiteCreationAndOnboarding validates payloads, quickstart progress and photo selection', () => {
  const { buildSiteCreationPayload, QuickStartTracker, togglePhotoPickerSelection } = load('WordPressSiteCreationAndOnboarding');
  assert.equal(buildSiteCreationPayload('My Site', 'mysite.wordpress.com', 'modern').domainName, 'mysite.wordpress.com');
  const qs = new QuickStartTracker();
  qs.completeTask('update_site_title');
  assert.equal(qs.completionPercent(), 67);
  assert.deepEqual(togglePhotoPickerSelection(['1'], '2'), ['1', '2']);
  assert.deepEqual(togglePhotoPickerSelection(['1', '2'], '1'), ['2']);
});

test('WordPressBloggingPromptsAndReminders and JetpackUtils validate schedules, QR tokens and overlays', () => {
  const { validateBloggingReminder, parseQRCodeAuthUri } = load('WordPressBloggingPromptsAndReminders');
  const { shouldShowJetpackOverlay, WordPressUtilHelpers } = load('WordPressJetpackAndCoreUtils');
  const sched = validateBloggingReminder({ siteId: 1, enabledDays: [5, 1, 5, 9], hour: 25, minute: -1, isPromptIncluded: true });
  assert.deepEqual(sched.enabledDays, [1, 5]);
  assert.equal(sched.hour, 23);
  assert.equal(parseQRCodeAuthUri('https://apps.wordpress.com/get/?token=qr-abc').dataToken, 'qr-abc');
  assert.equal(shouldShowJetpackOverlay(true, false), true);
  assert.equal(WordPressUtilHelpers.isValidHttpUrl('https://wordpress.org/news'), true);
});
