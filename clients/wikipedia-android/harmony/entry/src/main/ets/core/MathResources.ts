// Wikimedia's mobile MathJax bundle embeds its SVG font registry, while loading
// extended glyphs as separate scripts. Read that data without executing code.
export function isMathScript(url:string):boolean {
  return /^https:\/\/(?:meta\.wikimedia\.org|[a-z0-9-]+\.wikipedia\.org)\/api\/rest_v1\/data\/javascript\/mobile\/mathjax$/.test(url);
}
function arrayLiteral(source:string,start:number):string {
  if(source[start]!=='[')throw new Error('Unsupported MathJax font registry');
  let depth=0,quote='',escaped=false;
  for(let index=start;index<source.length&&index-start<500000;index++){
    const char=source[index];
    if(quote){if(escaped)escaped=false;else if(char==='\\')escaped=true;else if(char===quote)quote='';continue;}
    if(char==='"'||char==="'"){quote=char;continue;}
    if(char==='[')depth++;
    else if(char===']'&&--depth===0)return source.substring(start,index+1);
  }
  throw new Error('Incomplete MathJax font registry');
}
export function mathScriptResources(source:string,url:string):string[] {
  if(!isMathScript(url))return [];
  const fonts=/fontName\s*:\s*["'](mathjax-[a-z0-9-]+)["']\s*,\s*DefaultFont\s*:\s*([A-Za-z_$][\w$]*)/g;
  let font:RegExpExecArray|null;const result:string[]=[];
  while((font=fonts.exec(source))!==null){
    const owner=font[2].replace(/[$]/g,'\\$');
    const registry=new RegExp('\\b'+owner+'\\.dynamicFiles\\s*=\\s*[\\w$.]+\\.defineDynamicFiles\\(\\s*').exec(source);
    if(!registry)throw new Error('MathJax dynamic font registry is unavailable');
    const data=arrayLiteral(source,registry.index+registry[0].length);
    const files=/\[\s*["']([a-z][a-z0-9-]*)["']\s*,\s*\{/g;let file:RegExpExecArray|null;let count=0;
    while((file=files.exec(data))!==null){
      const resource=url+'/fonts/'+font[1]+'-font/svg/dynamic/'+file[1]+'.js';
      if(!result.includes(resource))result.push(resource);count++;
    }
    if(!count||count>256)throw new Error('Unsupported MathJax font registry size');
  }
  if(!result.length)throw new Error('MathJax font dependencies could not be determined');
  return result;
}
