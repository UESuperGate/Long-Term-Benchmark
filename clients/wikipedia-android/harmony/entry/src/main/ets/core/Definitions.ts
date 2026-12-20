import { HttpTransport, htmlText } from './WikiModel';
export interface DefinitionSpan { text:string; term:string; bold:boolean; italic:boolean; }
export interface Definition { definition:string; examples?:string[]; spans?:DefinitionSpan[]; exampleSpans?:DefinitionSpan[][]; }
export interface DefinitionUsage { partOfSpeech:string; definitions:Definition[]; }
export function definitionLinkTerm(url:string):string {
  if(!url.startsWith('/wiki/') && !url.startsWith('./'))return '';
  const tail=url.substring(url.lastIndexOf('/')+1).split('#');
  const value=tail[0].endsWith(':Glossary') && tail.length>1?tail[1]:tail[0];
  try{return decodeURIComponent(value).replace(/_/g,' ');}catch(_error){return value.replace(/_/g,' ');}
}
function definitionText(value:string):string {
  return htmlText(value).replace(/&nbsp;/g,'\u00a0').replace(/&lt;/g,'<').replace(/&gt;/g,'>').replace(/&#(x[0-9a-f]+|[0-9]+);/gi,(_all:string,number:string)=>{
    const code=number[0].toLowerCase()==='x'?parseInt(number.substring(1),16):parseInt(number,10);
    return code>0 && code<=0x10ffff && !(code>=0xd800 && code<=0xdfff)?String.fromCodePoint(code):'\ufffd';
  });
}
export function definitionSpans(html:string):DefinitionSpan[] {
  const spans:DefinitionSpan[]=[];let bold=0,italic=0,term='';
  // Only text and known formatting become native spans; remote HTML never runs.
  const cleaned=html.replace(/<(script|style)\b[^>]*>[\s\S]*?<\/\1\s*>/gi,'');
  const tokens=cleaned.match(/<[^>]*>|[^<]+/g) || [];
  for(const token of tokens){
    if(token[0]!=='<'){spans.push({text:definitionText(token),term,bold:bold>0,italic:italic>0});continue;}
    const tag=/^<\s*(\/?)\s*([a-z0-9]+)/i.exec(token);if(!tag)continue;
    const closing=tag[1]==='/',name=tag[2].toLowerCase();
    if(name==='b'||name==='strong')bold=Math.max(0,bold+(closing?-1:1));
    if(name==='i'||name==='em')italic=Math.max(0,italic+(closing?-1:1));
    if(name==='a'){
      const href=/\bhref\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))/i.exec(token);
      term=closing?'':href?definitionLinkTerm(definitionText(href[1] || href[2] || href[3] || '')):'';
    }
    if(name==='br' || (closing && ['p','li','div'].includes(name)))spans.push({text:'\n',term:'',bold:false,italic:false});
  }
  return spans;
}
export async function definitions(transport:HttpTransport,term:string,language:string):Promise<DefinitionUsage[]> {
  if(language!=='en')throw new Error('Definitions are available for English articles');
  const query=term.trim().replace(/\s+/g,'_');if(!query || query.length>512)throw new Error('Select a word or short phrase');
  // The pinned Android client retries even an already-lowercase query after a
  // transport, HTTP or decoding exception. Empty successful results do not retry.
  const candidates=[query,query.toLowerCase()];
  for(let i=0;i<candidates.length;i++){
    let data:Record<string,DefinitionUsage[]>;
    try {
      const response=await transport.request('https://en.wiktionary.org/api/rest_v1/page/definition/'+encodeURIComponent(candidates[i]),'GET','');
      if(response.status!==200)throw new Error(response.status===404?'No definitions found':'Dictionary request failed: HTTP '+response.status);
      data=JSON.parse(response.body) as Record<string,DefinitionUsage[]>;
    }catch(error){if(i+1<candidates.length)continue;throw error as Error;}
    const items=data.en;if(!Array.isArray(items) || !items.length)throw new Error('No definitions found');
    return items.map((item)=>({partOfSpeech:definitionText(item.partOfSpeech || ''),definitions:item.definitions.filter((entry)=>entry.definition.length>0).map((entry)=>({definition:definitionSpans(entry.definition).map((span)=>span.text).join(''),spans:definitionSpans(entry.definition),examples:(entry.examples || []).map((example)=>definitionSpans(example).map((span)=>span.text).join('')),exampleSpans:(entry.examples || []).map((example)=>definitionSpans(example))}))}));
  }
  throw new Error('No definitions found');
}
