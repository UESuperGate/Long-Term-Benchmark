import fs from 'node:fs';import path from 'node:path';import {pathToFileURL} from 'node:url';
const [artifact,inputs,reference,report]=process.argv.slice(2),copy=artifact.replace(/\.js$/,'.mjs');fs.copyFileSync(artifact,copy);
const module=await import(pathToFileURL(copy));
const lines=fs.readFileSync(inputs,'ascii').trimEnd().split('\n');
const expected=fs.readFileSync(reference,'ascii').replace(/\r/g,'').split('\n');expected.pop();
const differences=[];let index=0;
for(const line of lines){const input=Buffer.from(line,'base64').toString('utf16le'),want=Buffer.from(expected[index]||'','base64').toString('utf16le');let actual,error;
 try{actual=module.wordPressReaderSanitizeSlug(input);}catch(failure){error=String(failure);}
 if(actual!==want)differences.push({index,input,expected:want,actual,error});index++;
}
fs.writeFileSync(report,JSON.stringify({passed:differences.length===0&&expected.length===lines.length,cases:lines.length,differences,boundary:'Original unchanged method decisions on Java host vs generated JS; actual Android java.net.URI/regex parity remains pending.'},null,2)+'\n');
console.log(JSON.stringify({cases:lines.length,differences:differences.length}));if(differences.length||expected.length!==lines.length)process.exitCode=1;
