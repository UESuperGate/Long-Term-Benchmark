import fs from 'node:fs';
import path from 'node:path';
import {pathToFileURL} from 'node:url';
const [generated,reference,target,nativeFile]=process.argv.slice(2);
const moduleFile=path.join(path.dirname(generated),'WordPressReaderBody.mjs');
fs.copyFileSync(generated,moduleFile);
const {wordPressReaderBodyShell,wordPressReaderExcerptText}=await import(pathToFileURL(moduleFile));
const normalize=value=>value.replace(/gallery-only-class\d+/g,'gallery-only-class[RANDOM]');
const cases=[];
for(const line of fs.readFileSync(reference,'utf8').trimEnd().split(/\r?\n/)){
 const [raw,rtl,gallery,wide,sans,expected]=line.split('\t');
 const content=Buffer.from(raw,'base64').toString('utf8');
 const actual=wordPressReaderBodyShell(content,'https://wordpress.com/calypso/reader-mobile.css?timestamp=0',
  rtl==='true',gallery==='true',wide==='true',sans==='true',16,'#111111','#222222','#eeeeee','#bbbbbb','#999999','#2271b1',
  'https://public.example/one.js\nhttps://public.example/two.js');
 const original=Buffer.from(expected,'base64').toString('utf8');
 cases.push({content,rtl:rtl==='true',gallery:gallery==='true',wide:wide==='true',sans:sans==='true',
  passed:normalize(actual)===normalize(original),...(normalize(actual)===normalize(original)?{}:{expected:original,actual})});
}
const originalNative=JSON.parse(fs.readFileSync(nativeFile,'utf8'));
const excerptDifferences=originalNative.readerTitleVectors.flatMap(row=>{
 const actual=wordPressReaderExcerptText(row.input);
 return actual===row.excerpt?[]:[{input:row.input,expected:row.excerpt,actual}];
});
const report={passed:cases.length===64&&cases.every(row=>row.passed)&&excerptDifferences.length===0,
 actualAndroidExcerptCases:originalNative.readerTitleVectors.length,excerptDifferences,cases:cases.length,
 differences:cases.filter(row=>!row.passed),galleryRandomClassNormalized:true,
 boundary:'Cross-runtime conversion parity for unchanged original Java methods; JVM Bidi supplies explicit RTL input. Native Harmony Bidi/UI, source body preparation/media, platform resources and external CSS delivery are not accepted.'};
fs.writeFileSync(target,JSON.stringify(report,null,2)+'\n');
console.log(JSON.stringify({passed:report.passed,cases:report.cases,differences:report.differences.length}));
if(!report.passed)process.exitCode=1;
