// Host adapter for the production ArkTS converter; test data enters over stdin.
const fs = require('node:fs');
const path = require('node:path');
const ts = require(process.env.LTB_TYPESCRIPT || 'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const source = path.join(__dirname,'../harmony/entry/src/main/ets/platform/AttachmentBackup.ets');
const compiled = ts.transpileModule(fs.readFileSync(source,'utf8'), {
  compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020},
}).outputText;
const api = {};
new Function('exports','require',compiled)(api, name => {
  if (name !== '@ohos.util') throw new Error('Unexpected runtime dependency: '+name);
  return {default:{
    TextEncoder:class {encodeInto(text) {return new TextEncoder().encode(text);}},
    TextDecoder:{create(encoding,options) {return {decodeToString:bytes => new TextDecoder(encoding,options).decode(bytes)};}},
    Base64Helper:class {
      decodeSync(value) {return Uint8Array.from(Buffer.from(value,'base64'));}
      encodeToStringSync(value) {return Buffer.from(value).toString('base64');}
    },
  }};
});
const input = JSON.parse(fs.readFileSync(0,'utf8'));
const bytes = api.exportAttachmentPointer(input.pointer,input.portable);
const restored = api.restoreAttachmentPointer(Uint8Array.from(Buffer.from(input.referenceHex,'hex')),input.portable);
process.stdout.write(JSON.stringify({encodedHex:Buffer.from(bytes).toString('hex'),restored}));
