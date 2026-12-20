const fs=require('node:fs'),crypto=require('node:crypto'),assert=require('node:assert/strict');
const [resultPath]=process.argv.slice(2);
const result=JSON.parse(fs.readFileSync(resultPath,'utf8')).profile;
assert.equal(result.publicFixtureKeyHex,'000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f');
const key=Buffer.from(result.publicFixtureKeyHex,'hex');
const expected=[
 ['name',Buffer.from('Signal\0Fixture'),53],['name',Buffer.from('名'.repeat(20)),257],
 ['about',Buffer.alloc(254,97),512],['emoji',Buffer.from('📚'),32],['phoneNumberSharing',Buffer.from([1]),1],
];
assert.equal(result.fields.length,expected.length);
for(let index=0;index<expected.length;index++){
 const [field,plain,padding]=expected[index],row=result.fields[index];
 assert.equal(row.field,field);assert.deepEqual(Buffer.from(row.plain,'base64'),plain);
 const bytes=Buffer.from(row.encrypted,'base64');assert.equal(bytes.length,padding+28);
 const decipher=crypto.createDecipheriv('aes-256-gcm',key,bytes.subarray(0,12));
 decipher.setAuthTag(bytes.subarray(-16));
 const padded=Buffer.concat([decipher.update(bytes.subarray(12,-16)),decipher.final()]);
 assert.deepEqual(padded.subarray(0,plain.length),plain);assert(padded.subarray(plain.length).every(x=>x===0));
}
let encryptedWritePayloadVerified=false;
if(result.schemaVersion===2 || result.schemaVersion===3){
 const write=result.writePayload;
 assert.deepEqual(Object.keys(write).sort(),['version','name','about','aboutEmoji','paymentAddress','phoneNumberSharing','avatar','sameAvatar','commitment','badgeIds'].sort());
 assert.match(write.version,/^[0-9a-f]{64}$/);
 assert.equal(Buffer.from(write.commitment,'base64').length,97);
 assert.equal(write.avatar,false);assert.equal(write.sameAvatar,false);assert.deepEqual(write.badgeIds,[]);
 const payloadExpected=[['name',Buffer.from('Signal\0Fixture'),53],['about',Buffer.alloc(254,97),512],
  ['aboutEmoji',Buffer.from('📚'),32],['phoneNumberSharing',Buffer.from([1]),1],
  ['paymentAddress',Buffer.from([4,0,0,0,19,0,2,0]),554]];
 for(const [field,plain,padding] of payloadExpected){
  const bytes=Buffer.from(write[field],'base64');assert.equal(bytes.length,padding+28);
  const decipher=crypto.createDecipheriv('aes-256-gcm',key,bytes.subarray(0,12));decipher.setAuthTag(bytes.subarray(-16));
  const padded=Buffer.concat([decipher.update(bytes.subarray(12,-16)),decipher.final()]);
  assert.deepEqual(padded.subarray(0,plain.length),plain);assert(padded.subarray(plain.length).every(x=>x===0));
 }
 encryptedWritePayloadVerified=true;
}else assert.equal(result.schemaVersion,undefined);
let avatarCipherVerified=false;
if(result.schemaVersion===3){
 assert.equal(result.avatars.length,5);
 for(const [index,length] of [0,1,16,17,1025].entries()){
  const row=result.avatars[index],expectedPlain=Buffer.alloc(length);
  for(let i=0;i<length;i++)expectedPlain[i]=(i*29+255)%256;
  assert.deepEqual(Buffer.from(row.plain,'base64'),expectedPlain);
  const bytes=Buffer.from(row.encrypted,'base64');assert.equal(bytes.length,length+28);
  const decipher=crypto.createDecipheriv('aes-256-gcm',key,bytes.subarray(0,12));decipher.setAuthTag(bytes.subarray(-16));
  assert.deepEqual(Buffer.concat([decipher.update(bytes.subarray(12,-16)),decipher.final()]),expectedPlain);
 }
 avatarCipherVerified=true;
}
process.stdout.write(JSON.stringify({passed:true,fieldCount:expected.length,originalProfileCipherBucketsVerified:true,
 independentAesGcmAuthenticated:true,encryptedWritePayloadVerified,avatarCipherVerified,androidNativeProfileVectorPassed:false,fullProfileUiPassed:false}));
