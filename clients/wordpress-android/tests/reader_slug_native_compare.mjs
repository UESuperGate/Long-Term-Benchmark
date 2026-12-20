import fs from 'node:fs';import {pathToFileURL} from 'node:url';
const [modulePath,referencePath,reportPath]=process.argv.slice(2),module=await import(pathToFileURL(modulePath));
const native=JSON.parse(fs.readFileSync(referencePath,'utf8')),rows=native.readerSlugVectors;
if(!Array.isArray(rows))throw new Error('Missing actual Android slug vectors');
const differences=[];
for(let index=0;index<rows.length;index++){
 const row=rows[index],input=Buffer.from(row.inputBase64,'base64').toString('utf16le'),expected=Buffer.from(row.outputBase64,'base64').toString('utf16le');let actual,error;
 try{actual=module.wordPressReaderSanitizeSlug(input);}catch(failure){error=String(failure);}
 if(actual!==expected)differences.push({index,input,actual,expected,error});
}
const passed=rows.length===330&&!differences.length;
fs.writeFileSync(reportPath,JSON.stringify({passed,cases:rows.length,differences,actualAndroidReference:true,fullReaderUiPassed:false},null,2)+'\n');
console.log(JSON.stringify({passed,cases:rows.length,differences:differences.length}));if(!passed)process.exitCode=1;
