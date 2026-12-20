// Independent host verifier of ciphertext produced by the real OHOS pipeline.
// Keys are public upstream test vectors; never process a user's backup here.
const fs = require('node:fs');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const zlib = require('node:zlib');
const [resultPath, canonicalPath] = process.argv.slice(2);
const result = JSON.parse(fs.readFileSync(resultPath, 'utf8')).exported;
const bytes = Buffer.from(result.encoded, 'base64');
assert(bytes.length <= 2 * 1024 * 1024 && bytes.length === result.summary.encryptedBytes);
const encrypted = bytes.subarray(0, -32);
const tag = crypto.createHmac('sha256', Buffer.from('f425e22a607c529717e1e1b29f9fe139f9d1c7e7d01e371c7753c544a3026649', 'hex')).update(encrypted).digest();
assert(crypto.timingSafeEqual(tag, bytes.subarray(-32)));
const cipher = crypto.createDecipheriv('aes-256-cbc', Buffer.from('e143f4ad5668d8bfed2f88562f0693f53bda2c0e55c9d71730f30e24695fd6df', 'hex'), encrypted.subarray(0, 16));
const padded = Buffer.concat([cipher.update(encrypted.subarray(16)), cipher.final()]);
const {compressedBytes, paddingBytes, uncompressedBytes} = result.summary;
assert(Number.isSafeInteger(compressedBytes) && compressedBytes > 0);
assert(Number.isSafeInteger(paddingBytes) && paddingBytes >= 0);
assert.equal(padded.length, compressedBytes + paddingBytes);
assert(padded.subarray(compressedBytes).every(value => value === 0));
const decoded = zlib.gunzipSync(padded.subarray(0, compressedBytes), {maxOutputLength: 25 * 1024 * 1024});
assert.deepEqual(decoded, fs.readFileSync(canonicalPath));
assert.equal(decoded.length, uncompressedBytes);
process.stdout.write(JSON.stringify({passed: true, ciphertextSha256: crypto.createHash('sha256').update(bytes).digest('hex'),
  canonicalSha256: crypto.createHash('sha256').update(decoded).digest('hex'),
  authenticated: true, decrypted: true, gzipBytesExact: true, zeroPaddingVerified: true,
  summary: result.summary, fullDatabaseExport: false}));
