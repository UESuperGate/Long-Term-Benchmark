'use strict';
const fs = require('node:fs');
const path = require('node:path');
const ts = require(
  process.env.LTB_TYPESCRIPT ||
  'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript'
);

const etsDir = path.resolve(__dirname, '../harmony/entry/src/main/ets');

function loadMatrixClient(invokeImpl) {
  const nativeMock = { async invoke(op, ...args) { return invokeImpl(op, ...args); } };
  const mcExports = {};
  const mcCode = ts.transpileModule(fs.readFileSync(path.join(etsDir, 'platform/MatrixClient.ets'), 'utf8'), {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 },
  }).outputText;

  const base64Shim = {
    default: {
      TextEncoder: class { encodeInto(v) { return new TextEncoder().encode(v); } },
      TextDecoder: { create(e, o) { return { decodeToString: b => new TextDecoder(e, o).decode(b) }; } },
      Base64Helper: class {
        decodeSync(v) { return Uint8Array.from(Buffer.from(v, 'base64')); }
        encodeToStringSync(v) { return Buffer.from(v).toString('base64'); }
      },
    },
  };

  new Function('exports', 'require', mcCode)(mcExports, dep => {
    if (dep === 'libmatrixclient.so') return { default: nativeMock };
    if (dep === '@ohos.util') return base64Shim;
    if (dep === '@ohos.security.asset') return { default: { Tag: {}, DataType: {}, addSync() {}, querySync() { return []; }, removeSync() {} } };
    if (dep === '@ohos.security.cryptoFramework') return { default: { createRandom() { return { generateRandomSync(n) { return { data: new Uint8Array(n) }; } }; } } };
    if (dep === '@ohos.file.fs') return { default: { accessSync: () => false, rmSync: () => {}, unlinkSync: () => {}, mkdirSync: () => {} } };
    if (dep === '@ohos.base') return {};
    if (dep === '@ohos.app.ability.common') return {};
    if (dep === './ProtectedPin') return { ProtectedPin: class { async clearAfterLogout() {} } };
    if (dep === './MediaCache') return { MediaCache: class {} };
    if (dep === './LinkNewDevice') return { LinkDeviceClient: class {} };
    return {};
  });

  return mcExports;
}

module.exports = { loadMatrixClient, etsDir, ts };
