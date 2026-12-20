import fs from 'node:fs';
import {pathToFileURL} from 'node:url';
const [moduleFile,inputFile,referenceFile,target,mode]=process.argv.slice(2);
const {wordPressReaderPrepareBody,wordPressReaderHtml4Text}=await import(pathToFileURL(moduleFile));
const inputs=fs.readFileSync(inputFile,'utf8').split(/\r?\n/).slice(0,-1);
const expected=fs.readFileSync(referenceFile,'utf8').split(/\r?\n/).slice(0,-1);
const differences=[];
for(let index=0;index<inputs.length;index++){
 const input=Buffer.from(inputs[index],'base64').toString('utf16le');
 const original=Buffer.from(expected[index]||'','base64').toString('utf16le');
 const actual=mode==='decode'?wordPressReaderHtml4Text(input):wordPressReaderPrepareBody(input);
 if(actual!==original)differences.push({index,input,original,actual});
}
const report={passed:inputs.length===expected.length&&differences.length===0,cases:inputs.length,differences,
 boundary:'Real unchanged Jsoup1.16.2 body-fragment/style-attribute serialization and source src="// adjustment, JVM-to-generated-JS parity. No claim about media rewrites, Discover append or native Harmony Web runtime.'};
fs.writeFileSync(target,JSON.stringify(report,null,2)+'\n');
console.log(JSON.stringify({passed:report.passed,cases:report.cases,differences:report.differences.length}));
if(!report.passed)process.exitCode=1;
