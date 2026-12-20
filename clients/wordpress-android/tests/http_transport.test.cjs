'use strict';
const {rcpBoundary,utilBoundary}=require('./rcp_test_boundary.cjs');
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const ts = require(process.env.LTB_TYPESCRIPT || 'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const root = process.env.LTB_HTTP_SOURCE || path.resolve(__dirname, '../harmony/entry/src/main/ets');

function subject(replies) {
  const calls = [], cache = new Map();
  const native = {
    RequestMethod: Object.fromEntries(['GET', 'HEAD', 'POST', 'PUT', 'DELETE'].map(x => [x, x])),
    HttpDataType: { STRING: 0 },
    createHttp: () => ({
      async request(url, options) {
        calls.push({ url, ...structuredClone(options) });
        assert.ok(replies.length, 'Unexpected native HTTP request');
        const reply = replies.shift();
        if (reply instanceof Error) throw reply;
        return { responseCode: 200, header: {}, result: '', ...reply };
      },
      destroy() {},
    }),
  };
  function load(file) {
    if (cache.has(file)) return cache.get(file);
    const exports = {}; cache.set(file, exports);
    const code = ts.transpileModule(fs.readFileSync(file, 'utf8'), {
      compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 },
    }).outputText;
    new Function('exports', 'require', code)(exports, name => {
      if(name==='@kit.RemoteCommunicationKit')return rcpBoundary(native);if(name==='@ohos.util')return utilBoundary;
  if (name === '@ohos.net.http') return { default: native };
      if (name === '@ohos.base') return {};
      const imported = path.resolve(path.dirname(file), name);
      return load(fs.existsSync(imported + '.ts') ? imported + '.ts' : imported + '.ets');
    });
    return exports;
  }
  return { transport: new (load(path.join(root, 'platform/WordPressHttp.ets')).WordPressHttp)(), send:load(path.join(root,'platform/RcpHttp.ets')).rcpHttpNoRedirect, sendBytes:load(path.join(root,'platform/RcpHttp.ets')).rcpHttpNoRedirectBytes, calls };
}

test('real adapter follows a hostname-prefix redirect while clearing site credentials', async () => {
  const { transport, calls } = subject([{ responseCode: 302, header: { Location: 'https://site.test.attacker.invalid/login' } }, {}]);
  await transport.exchange('https://site.test/wp-login.php', 'POST', { Authorization: 'private', Cookie: 'session=private', 'X-WP-Nonce': 'private' }, 'private');
  assert.equal(calls.length, 2);
  assert.equal(calls[1].url, 'https://site.test.attacker.invalid/login');
  assert.equal(calls[1].header.Authorization, undefined);
  assert.equal(calls[1].header.Cookie, undefined);
  assert.equal(calls[1].header['X-WP-Nonce'], undefined);
});

test('real adapter retains method and body across 307/308, merging native cookies', async () => {
  const { transport, calls } = subject([
    { responseCode: 307, header: { Location: '../rest', 'Set-Cookie': ['next=ok; Path=/'] } },
    { responseCode: 308, header: { Location: '?page=2' } },
    { result: 'done' },
  ]);
  const reply = await transport.exchange('https://site.test/api/start', 'PUT', { Cookie: 'initial=ok' }, 'payload');
  assert.equal(reply.body, 'done');
  assert.deepEqual(calls.map(x => x.url), ['https://site.test/api/start', 'https://site.test/rest', 'https://site.test/rest?page=2']);
  assert.deepEqual(calls.map(x => x.method), ['PUT', 'PUT', 'PUT']);
  assert.deepEqual(calls.map(x => x.extraData), ['payload', 'payload', 'payload']);
  assert.match(calls[1].header.Cookie, /next=ok/);
});

test('real adapter follows POST 303 with GET without replaying its body', async () => {
  const { transport, calls } = subject([{ responseCode: 303, header: { Location: '/dashboard' } }, {}]);
  await transport.exchange('https://site.test/login', 'POST', {}, 'password=private');
  assert.deepEqual(calls.map(x => x.method), ['POST', 'GET']);
  assert.equal(calls[1].extraData, undefined);
});

test('real adapter represents PATCH through the supported WordPress method override', async () => {
  const { transport, calls } = subject([{}]);
  await transport.exchange('https://site.test/index.php?rest_route=/wp/v2/posts/42', 'PATCH', {}, '{"title":"Updated"}');
  assert.equal(calls[0].method, 'POST');
  assert.equal(calls[0].header['X-HTTP-Method-Override'], 'PATCH');
  assert.equal(calls[0].extraData, '{"title":"Updated"}');
});

test('real adapter keeps cross-origin media redirects and clears sensitive headers', async () => {
  for (const location of ['http://site.test/path', '//cdn.site.test:444/path']) {
    const { transport, calls } = subject([{ responseCode: 302, header: { Location: location } }, {}]);
    await transport.exchange('https://site.test/start', 'GET', { Cookie: 'private=1', Authorization: 'private', 'User-Agent': 'WordPress' });
    assert.equal(calls.length, 2, location);
    assert.equal(calls[1].header.Cookie, undefined);
    assert.equal(calls[1].header.Authorization, undefined);
    assert.equal(calls[1].header['User-Agent'], 'WordPress');
  }
});

test('real adapter rejects malformed authority and unsupported redirect schemes', async () => {
  for (const location of ['https://site.test@attacker.invalid/path', 'https://site.test\\@attacker.invalid/path', 'file:///private']) {
    const { transport, calls } = subject([{ responseCode: 302, header: { Location: location } }]);
    await transport.exchange('https://site.test/start', 'GET', { Cookie: 'private=1' });
    assert.equal(calls.length, 1, location);
  }
});

test('real adapter uses original OkHttp 301/302/303 method and entity-header rules', async () => {
  for (const code of [300, 301, 302, 303]) {
    for (const method of ['POST', 'PUT', 'PATCH', 'DELETE']) {
      const { transport, calls } = subject([{ responseCode: code, header: { Location: '/next' } }, {}]);
      await transport.exchange('https://site.test/start', method, { 'Content-Type': 'application/json', 'Content-Length': '7', 'Transfer-Encoding': 'chunked' }, 'payload');
      assert.equal(calls[1].method, 'GET', method + ' ' + code);
      assert.equal(calls[1].extraData, undefined);
      for (const name of ['Content-Type', 'Content-Length', 'Transfer-Encoding', 'X-HTTP-Method-Override']) assert.equal(calls[1].header[name], undefined);
    }
  }
});


test('opaque native failure never repeats the original POST',async()=>{
 const failure=Object.assign(new Error('Original native failure'),{code:2300047});
 const replies=[failure,{}],{transport,calls}=subject(replies);
 await assert.rejects(transport.exchange('https://site.test/login','POST',{},'private'),/Original native failure/);
 assert.equal(calls.length,1);assert.equal(replies.length,1);
});
test('first-dispatch RCP preserves split UTF8 and separate Set-Cookie values',async()=>{
 const bytes=Buffer.from('汉😀 end','utf8');
 const {send,calls}=subject([{responseCode:302,header:{Location:'/next','Set-Cookie':['a=one; Path=/','b=two; HttpOnly']},rawChunks:[bytes.subarray(0,1),bytes.subarray(1,4),bytes.subarray(4)]}]);
 const reply=await send('https://site.test/a','POST',{},'x',32);
 assert.equal(reply.body,'汉😀 end');assert.equal(reply.status,302);assert.equal(reply.location,'/next');
 assert.deepEqual(reply.cookies,['a=one; Path=/','b=two; HttpOnly']);assert.equal(calls.length,1);
});
test('stream size overflow cancels this single dispatch and never starts a fallback',async()=>{
 const {send,calls}=subject([{rawChunks:[Buffer.from('abc'),Buffer.from('def')]}]);
 await assert.rejects(send('https://site.test/a','GET',{},undefined,3),/exceeds its size limit/);
 assert.equal(calls.length,1);
});
test('real non-success HTTP status remains a response without write replay',async()=>{
 const {transport,calls}=subject([{responseCode:503,result:'public service failure'}]);
 const reply=await transport.exchange('https://site.test/a','POST',{},'x');
 assert.equal(reply.status,503);assert.equal(reply.body,'public service failure');assert.equal(calls.length,1);
});

test('private-media transport retains every binary byte without a UTF8 round trip',async()=>{
 const expected=Buffer.from([0,255,128,1,137,80,78,71,13,10]);
 const {sendBytes,calls}=subject([{header:{'Content-Type':'image/png'},rawChunks:[expected.subarray(0,3),expected.subarray(3)]}]);
 const reply=await sendBytes('https://site.wordpress.com/a.png','GET',{},undefined,1024,30000,30000);
 assert.deepEqual(Buffer.from(reply.body),expected);assert.equal(reply.headers['Content-Type'],'image/png');assert.equal(calls.length,1);
});
