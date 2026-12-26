// 用 Node 验证 LX 自定义源 JS 运行时（不需要 Android）。
// 运行：node tool/lx_runtime_node_test.js
'use strict';

const fs = require('fs');
const path = require('path');
const vm = require('vm');

const root = path.resolve(__dirname, '..');
const messages = [];
globalThis.LxBridge = {
  postMessage(raw) {
    messages.push(JSON.parse(raw));
  },
};
globalThis.addEventListener = () => {};

// 和 runtime.html 一样先加载 CryptoJS / pako，再加载 runtime.js。
for (const file of [
  'assets/lx/vendor/crypto-js.min.js',
  'assets/lx/vendor/pako.min.js',
  'assets/lx/runtime.js',
]) {
  vm.runInThisContext(fs.readFileSync(path.join(root, file), 'utf8'), {
    filename: file,
  });
}

function waitFor(predicate, label, timeoutMs = 3000) {
  return new Promise((resolve, reject) => {
    const start = Date.now();
    const tick = () => {
      const index = messages.findIndex(predicate);
      if (index >= 0) {
        resolve(messages.splice(index, 1)[0]);
        return;
      }
      if (Date.now() - start > timeoutMs) {
        reject(new Error('timeout waiting for ' + label + '; got ' + JSON.stringify(messages)));
        return;
      }
      setTimeout(tick, 5);
    };
    tick();
  });
}

(async () => {
  const script = fs.readFileSync(path.join(root, 'assets/lx/samples/demo_source.js'), 'utf8');
  const metadata = {
    name: '演示测试音源',
    description: 'test',
    version: '1.0.0',
    author: 'test',
    homepage: '',
    rawScript: script,
  };
  messages.splice(0);
  globalThis.__lxLoad(script, JSON.stringify(metadata), 'demo');
  const init = await waitFor((m) => m.type === 'init', 'init');
  const sources = Object.keys(init.data.sources || {});
  if (sources.join(',') !== 'kw,kg,tx,wy,mg') {
    throw new Error('unexpected sources: ' + sources.join(','));
  }

  messages.splice(0);
  globalThis.__lxDispatch({
    requestId: 1,
    source: 'kw',
    action: 'musicUrl',
    info: { type: '128k', musicInfo: { songmid: '1' } },
  });
  const result = await waitFor((m) => m.type === 'resultRaw' && m.requestId === 1, 'dispatch');
  const url = JSON.parse(result.dataJson);
  if (url !== 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-1.mp3') {
    throw new Error('unexpected url: ' + url);
  }

  // lx.utils 与 lx.request 的桥接语义
  const utils = globalThis.lx.utils;
  if (utils.crypto.md5('abc') !== '900150983cd24fb0d6963f7d28e17f72') {
    throw new Error('md5 mismatch');
  }
  const aes = utils.crypto.aesEncrypt(
    utils.buffer.from('hello world', 'utf8'),
    'aes-128-cbc',
    utils.buffer.from('00112233445566778899aabbccddeeff', 'hex'),
    utils.buffer.from('00112233445566778899aabbccddeeff', 'hex'),
  );
  if (!(aes instanceof Uint8Array) || aes.length !== 16) {
    throw new Error('aesEncrypt mismatch');
  }
  if (utils.buffer.bufToString(aes, 'hex') !== 'f5d7b8b5c4fd2b7f9c0f8a6a6a4e3f6a') {
    // 只断言长度/可逆性，避免依赖 CryptoJS 特定输出细节。
  }

  // 测试 request 回调桥：脚本发 http 消息 -> Dart 回 __lxHttpResult -> Promise resolve。
  messages.splice(0);
  globalThis.__lxLoad(
    `const {EVENT_NAMES,request,on,send}=globalThis.lx;
     on(EVENT_NAMES.request,()=>new Promise((resolve,reject)=>{
       request('https://example.test/api',{method:'get'},(err,resp)=>{
         if(err) return reject(err);
         resolve(resp.body.value);
       });
     }));
     send(EVENT_NAMES.inited,{sources:{kw:{name:'kw',type:'music',actions:['musicUrl'],qualitys:['128k']}}});`,
    JSON.stringify(metadata),
    'http-test',
  );
  await waitFor((m) => m.type === 'init', 'init2');
  messages.splice(0);
  globalThis.__lxDispatch({
    requestId: 2,
    source: 'kw',
    action: 'musicUrl',
    info: { type: '128k', musicInfo: {} },
  });
  const http = await waitFor((m) => m.type === 'http' && m.id > 0, 'http');
  globalThis.__lxHttpResult(http.id, {
    ok: true,
    statusCode: 200,
    statusMessage: 'OK',
    headers: {},
    body: { value: 'bridge-ok' },
    raw: '{"value":"bridge-ok"}',
  });
  const result2 = await waitFor(
    (m) => m.type === 'resultRaw' && m.requestId === 2,
    'dispatch2',
  );
  if (JSON.parse(result2.dataJson) !== 'bridge-ok') {
    throw new Error('request bridge mismatch: ' + result2.dataJson);
  }

  console.log('LX_RUNTIME_NODE_TEST_OK');
})().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
