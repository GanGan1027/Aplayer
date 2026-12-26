/*
 * 自定义音源运行时（Android WebView 版）。
 *
 * 实现 lx-music-desktop / lx-music-mobile 的 globalThis.lx API：
 *   EVENT_NAMES / request / on / send / utils / currentScriptInfo / env
 *
 * 脚本运行在隐藏 WebView 中，HTTP 请求通过 LxBridge 交给 Dart 的 Dio 发出，
 * 避免跨域限制；音频 URL 解析后由 just_audio 播放。
 */
(function () {
  'use strict';

  const bridge = globalThis.LxBridge;
  const EVENT_NAMES = { request: 'request', inited: 'inited', updateAlert: 'updateAlert' };
  const SUPPORTED_EVENT_NAMES = Object.values(EVENT_NAMES);
  const state = {
    scriptId: null,
    meta: {},
    api: null,
    handler: null,
    inited: false,
    alertShown: false,
  };
  let httpSeq = 0;
  const pendingHttp = new Map();

  function post(message) {
    try {
      if (!bridge) return;
      bridge.postMessage(JSON.stringify(message));
    } catch (error) {
      // 桥接消息太大或不可序列化时尽量报告错误，不让整个运行时崩溃。
      try {
        if (bridge) {
          bridge.postMessage(JSON.stringify({ type: 'log', level: 'error', message: String(error) }));
        }
      } catch (_) {}
    }
  }

  function postInitError(error) {
    const message = error && error.message ? error.message : String(error);
    post({ type: 'initError', scriptId: state.scriptId, message: message.slice(0, 4096) });
  }

  function postLog(level, args) {
    let text;
    try {
      text = Array.prototype.map.call(args, (item) => {
        if (item instanceof Error) return item.stack || item.message;
        if (typeof item === 'object') {
          try { return JSON.stringify(item); } catch (_) { return String(item); }
        }
        return String(item);
      }).join(' ');
    } catch (_) {
      text = '';
    }
    post({ type: 'log', level: level || 'log', message: text.slice(0, 4096) });
  }

  // ---------------------------------------------------------------------------
  // 字节 / Buffer 兼容层
  // ---------------------------------------------------------------------------
  function isWordArray(value) {
    return !!value && typeof value === 'object' && Array.isArray(value.words) &&
      typeof value.sigBytes === 'number';
  }

  function wordArrayFromBytes(bytes) {
    const words = [];
    for (let i = 0; i < bytes.length; i++) {
      words[i >>> 2] = (words[i >>> 2] || 0) | (bytes[i] << (24 - (i % 4) * 8));
    }
    return CryptoJS.lib.WordArray.create(words, bytes.length);
  }

  function wordArrayToBytes(wordArray) {
    const length = wordArray.sigBytes;
    const words = wordArray.words;
    const bytes = new Uint8Array(length);
    for (let i = 0; i < length; i++) {
      bytes[i] = (words[i >>> 2] >>> (24 - (i % 4) * 8)) & 0xff;
    }
    return bytes;
  }

  function bytesFromBase64(text) {
    const clean = String(text || '').replace(/\s+/g, '');
    return wordArrayToBytes(CryptoJS.enc.Base64.parse(clean));
  }

  function bytesFromHex(text) {
    const clean = String(text || '').replace(/\s+/g, '');
    return wordArrayToBytes(CryptoJS.enc.Hex.parse(clean));
  }

  function bytesFromString(text, encoding) {
    const enc = String(encoding || 'utf8').toLowerCase();
    if (enc === 'base64') return bytesFromBase64(text);
    if (enc === 'hex') return bytesFromHex(text);
    if (enc === 'binary' || enc === 'latin1' || enc === 'ascii') {
      const out = new Uint8Array(text.length);
      for (let i = 0; i < text.length; i++) out[i] = text.charCodeAt(i) & 0xff;
      return out;
    }
    return new TextEncoder().encode(String(text));
  }

  function toBytes(value, encoding) {
    if (value == null) return new Uint8Array(0);
    if (isWordArray(value)) return wordArrayToBytes(value);
    if (value instanceof ArrayBuffer) return new Uint8Array(value);
    if (value instanceof Uint8Array) return new Uint8Array(value.buffer, value.byteOffset, value.byteLength);
    if (ArrayBuffer.isView(value)) return new Uint8Array(value.buffer, value.byteOffset, value.byteLength);
    if (Array.isArray(value)) return new Uint8Array(value);
    if (typeof value === 'string') return bytesFromString(value, encoding || 'utf8');
    // 可迭代对象 / 类数组对象
    if (typeof value.length === 'number') {
      try { return Uint8Array.from(value); } catch (_) {}
    }
    return new TextEncoder().encode(String(value));
  }

  function bytesToString(value, encoding) {
    const enc = String(encoding || 'utf8').toLowerCase();
    const bytes = value instanceof Uint8Array ? value : toBytes(value);
    if (enc === 'base64') return CryptoJS.enc.Base64.stringify(wordArrayFromBytes(bytes));
    if (enc === 'hex') return CryptoJS.enc.Hex.stringify(wordArrayFromBytes(bytes));
    if (enc === 'binary' || enc === 'latin1') {
      let out = '';
      for (let i = 0; i < bytes.length; i++) out += String.fromCharCode(bytes[i]);
      return out;
    }
    return new TextDecoder().decode(bytes);
  }

  class LXBuffer extends Uint8Array {
    static from(value, encoding) {
      const bytes = toBytes(value, encoding);
      const out = new LXBuffer(bytes.length);
      out.set(bytes);
      return out;
    }

    static alloc(size, fill) {
      const out = new LXBuffer(Math.max(0, size | 0));
      if (fill != null) {
        if (typeof fill === 'string') {
          out.fill(fill.charCodeAt(0) & 0xff);
        } else {
          out.fill(fill);
        }
      }
      return out;
    }

    static concat(list, length) {
      const arrays = (list || []).map((item) => toBytes(item));
      const total = length == null ? arrays.reduce((n, a) => n + a.length, 0) : length;
      const out = new LXBuffer(total);
      let offset = 0;
      for (const arr of arrays) {
        if (offset >= total) break;
        const take = Math.min(arr.length, total - offset);
        out.set(arr.subarray(0, take), offset);
        offset += take;
      }
      return out;
    }

    static isBuffer(value) {
      return value instanceof Uint8Array;
    }

    toString(encoding) {
      return bytesToString(this, encoding || 'utf8');
    }
  }

  function toLXBuffer(value, encoding) {
    return LXBuffer.from(value, encoding);
  }

  // ---------------------------------------------------------------------------
  // lx.utils.crypto
  // ---------------------------------------------------------------------------
  function aesEncrypt(buffer, mode, key, iv) {
    let algorithm = String(mode || 'aes-128-cbc').toLowerCase();
    if (algorithm.indexOf('aes-') !== 0) {
      throw new Error('Unsupported AES mode: ' + mode);
    }
    const isEcb = algorithm.indexOf('ecb') >= 0;
    const isCtr = algorithm.indexOf('ctr') >= 0;
    let cMode;
    if (isEcb) cMode = CryptoJS.mode.ECB;
    else if (isCtr) cMode = CryptoJS.mode.CTR;
    else cMode = CryptoJS.mode.CBC;
    const options = {
      mode: cMode,
      padding: (isEcb || algorithm.indexOf('cbc') >= 0) ? CryptoJS.pad.Pkcs7 : CryptoJS.pad.NoPadding,
    };
    if (!isEcb && iv != null) options.iv = wordArrayFromBytes(toBytes(iv));
    const encrypted = CryptoJS.AES.encrypt(
      wordArrayFromBytes(toBytes(buffer)),
      wordArrayFromBytes(toBytes(key)),
      options,
    );
    return LXBuffer.from(wordArrayToBytes(encrypted.ciphertext));
  }

  function md5(value) {
    return CryptoJS.MD5(typeof value === 'string' ? value : wordArrayFromBytes(toBytes(value)))
      .toString(CryptoJS.enc.Hex);
  }

  function randomBytes(size) {
    const length = Math.max(0, size | 0);
    const bytes = new Uint8Array(length);
    if (globalThis.crypto && globalThis.crypto.getRandomValues) {
      globalThis.crypto.getRandomValues(bytes);
    } else {
      for (let i = 0; i < length; i++) bytes[i] = Math.floor(Math.random() * 256);
    }
    return LXBuffer.from(bytes);
  }

  // ---- 最小 RSA 公钥加密（对应桌面运行时 RSA_NO_PADDING 的整数幂语义） ----
  function readDerLength(bytes, offset) {
    let length = bytes[offset++];
    if (length & 0x80) {
      const count = length & 0x7f;
      length = 0;
      for (let i = 0; i < count; i++) length = (length << 8) | bytes[offset++];
    }
    return { length, offset };
  }

  function collectDerIntegers(bytes, start, end, out) {
    let offset = start;
    while (offset < end) {
      const tag = bytes[offset++];
      if (offset >= end) break;
      const r = readDerLength(bytes, offset);
      offset = r.offset;
      const contentEnd = Math.min(end, offset + r.length);
      if (tag === 0x02) {
        out.push(bytes.slice(offset, contentEnd));
      } else if ((tag & 0x20) !== 0) {
        collectDerIntegers(bytes, offset, contentEnd, out);
      } else if (tag === 0x03) {
        // BIT STRING: 第一字节是 unused bits，其后可能是 RSAPublicKey SEQUENCE。
        const innerStart = offset + (contentEnd > offset ? 1 : 0);
        if (innerStart < contentEnd && bytes[innerStart] === 0x30) {
          collectDerIntegers(bytes, innerStart, contentEnd, out);
        }
      }
      offset = contentEnd;
    }
  }

  function bytesToBigInt(bytes) {
    let value = 0n;
    for (let i = 0; i < bytes.length; i++) value = (value << 8n) | BigInt(bytes[i]);
    return value;
  }

  function bigIntToBytes(value, length) {
    const out = new Uint8Array(length);
    let v = value;
    for (let i = length - 1; i >= 0; i--) {
      out[i] = Number(v & 0xffn);
      v >>= 8n;
    }
    return out;
  }

  function modPow(base, exponent, modulus) {
    let result = 1n;
    let b = base % modulus;
    let e = exponent;
    while (e > 0n) {
      if (e & 1n) result = (result * b) % modulus;
      b = (b * b) % modulus;
      e >>= 1n;
    }
    return result;
  }

  function rsaEncrypt(buffer, key) {
    if (typeof key !== 'string') throw new Error('rsaEncrypt requires a PEM public key');
    const pem = key.trim();
    const body = pem
      .replace(/-----BEGIN[^-]+-----/g, '')
      .replace(/-----END[^-]+-----/g, '')
      .replace(/\s+/g, '');
    const der = bytesFromBase64(body);
    const integers = [];
    collectDerIntegers(der, 0, der.length, integers);
    if (integers.length < 2) throw new Error('Invalid RSA public key');
    const sorted = integers.slice().sort((a, b) => b.length - a.length);
    const modBytes = sorted[0];
    const expBytes = sorted[sorted.length - 1];
    const n = bytesToBigInt(modBytes);
    const e = bytesToBigInt(expBytes);
    let message = toBytes(buffer);
    if (message.length > modBytes.length) message = message.slice(message.length - modBytes.length);
    const padded = new Uint8Array(modBytes.length);
    padded.set(message, modBytes.length - message.length);
    const m = bytesToBigInt(padded);
    const c = modPow(m, e, n);
    return LXBuffer.from(bigIntToBytes(c, modBytes.length));
  }

  const lxUtils = {
    buffer: {
      from: function (value, encoding) {
        return LXBuffer.from(value, encoding);
      },
      bufToString: function (buffer, format) {
        return bytesToString(buffer, format);
      },
    },
    crypto: {
      aesEncrypt: aesEncrypt,
      rsaEncrypt: rsaEncrypt,
      randomBytes: randomBytes,
      md5: md5,
    },
    zlib: {
      inflate: function (buffer) {
        return Promise.resolve().then(function () {
          if (!globalThis.pako) throw new Error('zlib runtime unavailable');
          return LXBuffer.from(globalThis.pako.inflate(toBytes(buffer)));
        });
      },
      deflate: function (buffer) {
        return Promise.resolve().then(function () {
          if (!globalThis.pako) throw new Error('zlib runtime unavailable');
          return LXBuffer.from(globalThis.pako.deflate(toBytes(buffer)));
        });
      },
    },
  };

  // ---------------------------------------------------------------------------
  // lx 对象与事件
  // ---------------------------------------------------------------------------
  function createLx(meta) {
    const api = {
      EVENT_NAMES: EVENT_NAMES,
      request: function (url, options, callback) {
        if (typeof options === 'function') {
          callback = options;
          options = {};
        }
        const opts = options && typeof options === 'object' ? options : {};
        const id = ++httpSeq;
        if (typeof callback === 'function') pendingHttp.set(id, callback);
        const payloadOptions = {
          method: (opts.method || 'get').toString(),
          headers: opts.headers || {},
          body: opts.body,
          form: opts.form,
          formData: opts.formData,
          timeout: typeof opts.timeout === 'number' ? opts.timeout : undefined,
          responseType: opts.responseType,
        };
        try {
          post({
            type: 'http',
            id: id,
            url: String(url),
            options: JSON.parse(JSON.stringify(payloadOptions)),
          });
        } catch (error) {
          pendingHttp.delete(id);
          if (typeof callback === 'function') {
            Promise.resolve().then(function () { callback(error, null, null); });
          }
        }
        return function cancel() {
          pendingHttp.delete(id);
        };
      },
      send: function (eventName, data) {
        return new Promise(function (resolve, reject) {
          if (!SUPPORTED_EVENT_NAMES.includes(eventName)) {
            reject(new Error('The event is not supported: ' + eventName));
            return;
          }
          if (eventName === EVENT_NAMES.inited) {
            if (state.inited) {
              reject(new Error('Script is inited'));
              return;
            }
            state.inited = true;
            post({ type: 'init', scriptId: state.scriptId, data: data || {} });
            resolve();
            return;
          }
          if (eventName === EVENT_NAMES.updateAlert) {
            if (state.alertShown) {
              reject(new Error('The update alert can only be called once.'));
              return;
            }
            state.alertShown = true;
            const payload = data && typeof data === 'object' ? data : {};
            post({
              type: 'updateAlert',
              log: typeof payload.log === 'string' ? payload.log.slice(0, 1024) : '',
              updateUrl: typeof payload.updateUrl === 'string' ? payload.updateUrl.slice(0, 1024) : '',
            });
            resolve();
            return;
          }
          reject(new Error('Unknown event name: ' + eventName));
        });
      },
      on: function (eventName, handler) {
        if (!SUPPORTED_EVENT_NAMES.includes(eventName)) {
          return Promise.reject(new Error('The event is not supported: ' + eventName));
        }
        if (eventName !== EVENT_NAMES.request) {
          return Promise.reject(new Error('The event is not supported: ' + eventName));
        }
        if (typeof handler !== 'function') {
          return Promise.reject(new Error('Event handler must be a function'));
        }
        state.handler = handler;
        return Promise.resolve();
      },
      utils: lxUtils,
      currentScriptInfo: {
        name: meta.name || '',
        description: meta.description || '',
        version: meta.version || '',
        author: meta.author || '',
        homepage: meta.homepage || '',
        rawScript: meta.rawScript || '',
      },
      version: '2.0.0',
      env: 'mobile',
    };
    return api;
  }

  // ---------------------------------------------------------------------------
  // 由 Dart 调用的入口
  // ---------------------------------------------------------------------------
  globalThis.__lxLoad = function (scriptText, metadataJson, scriptId) {
    let meta = {};
    try { meta = JSON.parse(metadataJson || '{}'); } catch (_) {}
    state.scriptId = scriptId || null;
    state.meta = meta || {};
    state.handler = null;
    state.inited = false;
    state.alertShown = false;
    pendingHttp.clear();
    httpSeq = 0;

    const api = createLx(meta || {});
    state.api = api;
    globalThis.lx = api;

    let source = String(scriptText || '');
    if (source.charCodeAt(0) === 0xFEFF) source = source.slice(1);
    try {
      // 用 new Function 创建独立函数作用域：不同脚本里的顶层 const/let 不会冲突。
      const factory = new Function(
        'lx',
        '"use strict";\n' + source + '\n//# sourceURL=lx_source_' + (state.scriptId || 'current') + '.js',
      );
      factory.call(globalThis, api);
      return 'ok';
    } catch (error) {
      state.inited = true;
      postInitError(error);
      return 'error';
    }
  };

  globalThis.__lxDispatch = function (payload) {
    const requestId = payload && payload.requestId;
    const sendResult = function (ok, value) {
      if (ok) {
        let serialized;
        try {
          serialized = JSON.stringify(value === undefined ? null : value);
        } catch (error) {
          post({ type: 'result', requestId: requestId, ok: false, error: 'Result is not serializable: ' + error });
          return;
        }
        post({ type: 'resultRaw', requestId: requestId, ok: true, dataJson: serialized });
      } else {
        const message = value && value.message ? value.message : String(value || 'unknown error');
        post({ type: 'result', requestId: requestId, ok: false, error: message.slice(0, 2048) });
      }
    };
    if (!state.handler) {
      sendResult(false, 'The source script has not registered the request handler');
      return;
    }
    let promise;
    try {
      promise = state.handler.call(null, {
        source: payload.source,
        action: payload.action,
        info: payload.info,
      });
    } catch (error) {
      sendResult(false, error);
      return;
    }
    Promise.resolve(promise).then(function (value) {
      sendResult(true, value);
    }).catch(function (error) {
      sendResult(false, error);
    });
  };

  globalThis.__lxHttpResult = function (id, payload) {
    const callback = pendingHttp.get(id);
    if (!callback) return;
    pendingHttp.delete(id);
    try {
      if (!payload || payload.ok === false) {
        callback(new Error((payload && payload.error) || 'Request failed'), null, null);
        return;
      }
      const response = {
        statusCode: payload.statusCode,
        statusMessage: payload.statusMessage || '',
        headers: payload.headers || {},
        body: payload.body,
        raw: payload.raw,
      };
      callback(null, response, payload.body);
    } catch (error) {
      postInitError(error);
    }
  };

  globalThis.__lxReset = function () {
    pendingHttp.clear();
    state.handler = null;
    state.inited = false;
    state.alertShown = false;
  };

  // 开发/诊断：把日志也送回 Dart。真实的 console 仍保留给 WebView。
  const nativeConsole = globalThis.console || {};
  const wrappedConsole = {};
  ['log', 'info', 'warn', 'error'].forEach(function (level) {
    wrappedConsole[level] = function () {
      postLog(level, arguments);
      if (nativeConsole && typeof nativeConsole[level] === 'function') {
        try { nativeConsole[level].apply(nativeConsole, arguments); } catch (_) {}
      }
    };
  });
  globalThis.console = Object.assign({}, nativeConsole, wrappedConsole);

  globalThis.addEventListener('error', function (event) {
    const message = event && event.message ? event.message : 'Unknown script error';
    if (!state.inited) postInitError(new Error(message));
    else post({ type: 'log', level: 'error', message: message });
  });
  globalThis.addEventListener('unhandledrejection', function (event) {
    const reason = event && event.reason;
    const message = reason && reason.message ? reason.message : String(reason);
    if (!state.inited) postInitError(new Error(message));
    else post({ type: 'log', level: 'error', message: message });
  });

  if (bridge) {
    post({ type: 'runtimeReady' });
  }
})();
