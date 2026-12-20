// XML-RPC wire types follow the pinned FluxC 2.53.0 XMLRPCSerializer.
export interface RpcStruct { [key:string]:RpcValue; }
export class RpcBinary {constructor(public data:string){}}
export class RpcDate {constructor(public value:string){}}
export type RpcValue=string|number|boolean|null|RpcValue[]|RpcStruct|RpcBinary|RpcDate;
interface XmlNode {name:string;text:string;children:XmlNode[];}
function escaped(value:string):string{return value.replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;').replace(/'/g,'&apos;');}
function decoded(value:string):string {
  return value.replace(/&([^;]+);/g,(_all:string,entity:string)=>{
    const predefined:Record<string,string>={amp:'&',lt:'<',gt:'>',quot:'"',apos:"'"};if(Object.prototype.hasOwnProperty.call(predefined,entity))return predefined[entity];
    const numeric=/^#(x[0-9a-f]+|\d+)$/i.exec(entity);if(!numeric)throw new Error('Unsupported XML entity');
    const code=numeric[1][0].toLowerCase()==='x'?parseInt(numeric[1].slice(1),16):Number(numeric[1]);
    if(!Number.isInteger(code)||code<0||code>0x10ffff||(code>=0xd800&&code<=0xdfff))throw new Error('Invalid XML character');return String.fromCodePoint(code);
  });
}
class XmlParser {
  private at=0;private count=0;
  constructor(private source:string){if(source.length>64*1024*1024 || /<!DOCTYPE|<!ENTITY/i.test(source))throw new Error('Unsupported XML document');}
  private space():void{while(/\s/.test(this.source[this.at] || '') && this.at<this.source.length)this.at++;}
  parse():XmlNode {
    this.space();if(this.source.startsWith('<?xml',this.at)){const end=this.source.indexOf('?>',this.at);if(end<0)throw new Error('Invalid XML declaration');this.at=end+2;this.space();}
    const result=this.node(0);this.space();if(this.at!==this.source.length)throw new Error('Unexpected XML suffix');return result;
  }
  private node(depth:number):XmlNode {
    if(depth>128 || ++this.count>500000)throw new Error('XML structure exceeds supported limits');
    const match=/^<([a-zA-Z_][\w.:-]*)\s*(\/?)>/.exec(this.source.slice(this.at));if(!match)throw new Error('Invalid XML element');this.at+=match[0].length;
    const result:XmlNode={name:match[1],text:'',children:[]};if(match[2])return result;
    while(this.at<this.source.length){
      if(this.source.startsWith('</',this.at)){const close=/^<\/([\w.:-]+)\s*>/.exec(this.source.slice(this.at));if(!close || close[1]!==result.name)throw new Error('Mismatched XML element');this.at+=close[0].length;return result;}
      if(this.source.startsWith('<!--',this.at)){const end=this.source.indexOf('-->',this.at+4);if(end<0)throw new Error('Invalid XML comment');this.at=end+3;continue;}
      if(this.source.startsWith('<![CDATA[',this.at)){const end=this.source.indexOf(']]>',this.at+9);if(end<0)throw new Error('Invalid XML CDATA');result.text+=this.source.slice(this.at+9,end);this.at=end+3;continue;}
      if(this.source[this.at]==='<'){result.children.push(this.node(depth+1));continue;}
      const end=this.source.indexOf('<',this.at);if(end<0)throw new Error('Unclosed XML element');result.text+=decoded(this.source.slice(this.at,end));this.at=end;
    }
    throw new Error('Unclosed XML document');
  }
}
function child(node:XmlNode,name:string):XmlNode {const matches=node.children.filter(item=>item.name===name);if(matches.length!==1)throw new Error('Expected XML '+name);return matches[0];}
function value(node:XmlNode):RpcValue {
  if(node.name!=='value')throw new Error('Expected XML-RPC value');if(!node.children.length)return node.text;if(node.children.length!==1)throw new Error('Invalid XML-RPC value');
  const item=node.children[0],text=item.text.trim();
  if(item.name==='string')return item.text;
  if(['int','i4','i8'].includes(item.name)){if(!/^-?\d+$/.test(text))throw new Error('Invalid XML-RPC integer');const number=Number(text);return Number.isSafeInteger(number)?number:text;}
  if(item.name==='double'){const number=Number(text);if(!text||!Number.isFinite(number))throw new Error('Invalid XML-RPC number');return number;}
  if(item.name==='boolean'){if(!['0','1'].includes(text))throw new Error('Invalid XML-RPC boolean');return text==='1';}
  if(item.name==='nil')return null;
  if(item.name==='dateTime.iso8601')return new RpcDate(text);
  if(item.name==='base64'){const data=text.replace(/\s/g,'');if(!/^(?:[A-Za-z0-9+/]{4})*(?:[A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?$/.test(data))throw new Error('Invalid XML-RPC binary');return new RpcBinary(data);}
  if(item.name==='array')return child(item,'data').children.map(value);
  if(item.name==='struct'){
    const record:RpcStruct=Object.create(null);for(const member of item.children){if(member.name!=='member')throw new Error('Invalid XML-RPC struct');const key=child(member,'name').text;if(Object.prototype.hasOwnProperty.call(record,key))throw new Error('Duplicate XML-RPC member');record[key]=value(child(member,'value'));}return record;
  }
  throw new Error('Unsupported XML-RPC value type');
}
export class RpcFault extends Error {constructor(public code:number,message:string){super(message);this.name='RpcFault';}}
export function rpcResponse(xml:string):RpcValue {
  const root=new XmlParser(xml.replace(/^\uFEFF/,'')).parse();if(root.name!=='methodResponse')throw new Error('Not an XML-RPC response');
  const fault=root.children.find(item=>item.name==='fault');if(fault){const details=rpcObject(value(child(fault,'value')));throw new RpcFault(Number(details.faultCode),String(details.faultString || 'WordPress request failed'));}
  const params=child(root,'params');if(params.children.length!==1 || params.children[0].name!=='param')throw new Error('Invalid XML-RPC response parameters');return value(child(params.children[0],'value'));
}
export function rpcObject(value:RpcValue):RpcStruct {if(!value || typeof value!=='object'||Array.isArray(value))throw new Error('Expected XML-RPC object');return value as RpcStruct;}
export function rpcArray(value:RpcValue):RpcValue[]{if(!Array.isArray(value))throw new Error('Expected XML-RPC array');return value;}
function encoded(value:RpcValue,depth:number=0):string {
  if(depth>128)throw new Error('XML-RPC value is too deeply nested');let content:string;
  if(value===null)content='<nil/>';
  else if(typeof value==='string')content='<string>'+escaped(value)+'</string>';
  else if(typeof value==='boolean')content='<boolean>'+(value?'1':'0')+'</boolean>';
  else if(typeof value==='number'){
    if(!Number.isFinite(value) || (Number.isInteger(value)&&!Number.isSafeInteger(value)))throw new Error('Invalid XML-RPC numeric value');
    const type=Number.isInteger(value)?(value>=-2147483648&&value<=2147483647?'i4':'string'):'double';content='<'+type+'>'+value+'</'+type+'>';
  }else if(Array.isArray(value))content='<array><data>'+value.map(item=>encoded(item,depth+1)).join('')+'</data></array>';
  else if(value instanceof RpcBinary)content='<base64>'+escaped(value.data)+'</base64>';
  else if(value instanceof RpcDate)content='<dateTime.iso8601>'+escaped(value.value)+'</dateTime.iso8601>';
  else content='<struct>'+Object.keys(value).map(key=>'<member><name>'+escaped(key)+'</name>'+encoded((value as RpcStruct)[key],depth+1)+'</member>').join('')+'</struct>';
  return '<value>'+content+'</value>';
}
export function rpcRequest(method:string,parameters:RpcValue[]):string {
  if(!/^[a-zA-Z][\w.]+$/.test(method))throw new Error('Invalid XML-RPC method');
  return '<?xml version="1.0" encoding="UTF-8"?><methodCall><methodName>'+method+'</methodName><params>'+parameters.map(parameter=>'<param>'+encoded(parameter)+'</param>').join('')+'</params></methodCall>';
}
