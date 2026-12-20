import { Parser, parseFragment, serializeOuter, defaultTreeAdapter } from 'parse5';
const html4={"AElig": "\u00c6", "Aacute": "\u00c1", "Acirc": "\u00c2", "Agrave": "\u00c0", "Alpha": "\u0391", "Aring": "\u00c5", "Atilde": "\u00c3", "Auml": "\u00c4", "Beta": "\u0392", "Ccedil": "\u00c7", "Chi": "\u03a7", "Dagger": "\u2021", "Delta": "\u0394", "ETH": "\u00d0", "Eacute": "\u00c9", "Ecirc": "\u00ca", "Egrave": "\u00c8", "Epsilon": "\u0395", "Eta": "\u0397", "Euml": "\u00cb", "Gamma": "\u0393", "Iacute": "\u00cd", "Icirc": "\u00ce", "Igrave": "\u00cc", "Iota": "\u0399", "Iuml": "\u00cf", "Kappa": "\u039a", "Lambda": "\u039b", "Mu": "\u039c", "Ntilde": "\u00d1", "Nu": "\u039d", "OElig": "\u0152", "Oacute": "\u00d3", "Ocirc": "\u00d4", "Ograve": "\u00d2", "Omega": "\u03a9", "Omicron": "\u039f", "Oslash": "\u00d8", "Otilde": "\u00d5", "Ouml": "\u00d6", "Phi": "\u03a6", "Pi": "\u03a0", "Prime": "\u2033", "Psi": "\u03a8", "Rho": "\u03a1", "Scaron": "\u0160", "Sigma": "\u03a3", "THORN": "\u00de", "Tau": "\u03a4", "Theta": "\u0398", "Uacute": "\u00da", "Ucirc": "\u00db", "Ugrave": "\u00d9", "Upsilon": "\u03a5", "Uuml": "\u00dc", "Xi": "\u039e", "Yacute": "\u00dd", "Yuml": "\u0178", "Zeta": "\u0396", "aacute": "\u00e1", "acirc": "\u00e2", "acute": "\u00b4", "aelig": "\u00e6", "agrave": "\u00e0", "alefsym": "\u2135", "alpha": "\u03b1", "amp": "&", "and": "\u2227", "ang": "\u2220", "aring": "\u00e5", "asymp": "\u2248", "atilde": "\u00e3", "auml": "\u00e4", "bdquo": "\u201e", "beta": "\u03b2", "brvbar": "\u00a6", "bull": "\u2022", "cap": "\u2229", "ccedil": "\u00e7", "cedil": "\u00b8", "cent": "\u00a2", "chi": "\u03c7", "circ": "\u02c6", "clubs": "\u2663", "cong": "\u2245", "copy": "\u00a9", "crarr": "\u21b5", "cup": "\u222a", "curren": "\u00a4", "dArr": "\u21d3", "dagger": "\u2020", "darr": "\u2193", "deg": "\u00b0", "delta": "\u03b4", "diams": "\u2666", "divide": "\u00f7", "eacute": "\u00e9", "ecirc": "\u00ea", "egrave": "\u00e8", "empty": "\u2205", "emsp": "\u2003", "ensp": "\u2002", "epsilon": "\u03b5", "equiv": "\u2261", "eta": "\u03b7", "eth": "\u00f0", "euml": "\u00eb", "euro": "\u20ac", "exist": "\u2203", "fnof": "\u0192", "forall": "\u2200", "frac12": "\u00bd", "frac14": "\u00bc", "frac34": "\u00be", "frasl": "\u2044", "gamma": "\u03b3", "ge": "\u2265", "gt": ">", "hArr": "\u21d4", "harr": "\u2194", "hearts": "\u2665", "hellip": "\u2026", "iacute": "\u00ed", "icirc": "\u00ee", "iexcl": "\u00a1", "igrave": "\u00ec", "image": "\u2111", "infin": "\u221e", "int": "\u222b", "iota": "\u03b9", "iquest": "\u00bf", "isin": "\u2208", "iuml": "\u00ef", "kappa": "\u03ba", "lArr": "\u21d0", "lambda": "\u03bb", "lang": "\u2329", "laquo": "\u00ab", "larr": "\u2190", "lceil": "\u2308", "ldquo": "\u201c", "le": "\u2264", "lfloor": "\u230a", "lowast": "\u2217", "loz": "\u25ca", "lrm": "\u200e", "lsaquo": "\u2039", "lsquo": "\u2018", "lt": "<", "macr": "\u00af", "mdash": "\u2014", "micro": "\u00b5", "middot": "\u00b7", "minus": "\u2212", "mu": "\u03bc", "nabla": "\u2207", "nbsp": "\u00a0", "ndash": "\u2013", "ne": "\u2260", "ni": "\u220b", "not": "\u00ac", "notin": "\u2209", "nsub": "\u2284", "ntilde": "\u00f1", "nu": "\u03bd", "oacute": "\u00f3", "ocirc": "\u00f4", "oelig": "\u0153", "ograve": "\u00f2", "oline": "\u203e", "omega": "\u03c9", "omicron": "\u03bf", "oplus": "\u2295", "or": "\u2228", "ordf": "\u00aa", "ordm": "\u00ba", "oslash": "\u00f8", "otilde": "\u00f5", "otimes": "\u2297", "ouml": "\u00f6", "para": "\u00b6", "part": "\u2202", "permil": "\u2030", "perp": "\u22a5", "phi": "\u03c6", "pi": "\u03c0", "piv": "\u03d6", "plusmn": "\u00b1", "pound": "\u00a3", "prime": "\u2032", "prod": "\u220f", "prop": "\u221d", "psi": "\u03c8", "quot": "\"", "rArr": "\u21d2", "radic": "\u221a", "rang": "\u232a", "raquo": "\u00bb", "rarr": "\u2192", "rceil": "\u2309", "rdquo": "\u201d", "real": "\u211c", "reg": "\u00ae", "rfloor": "\u230b", "rho": "\u03c1", "rlm": "\u200f", "rsaquo": "\u203a", "rsquo": "\u2019", "sbquo": "\u201a", "scaron": "\u0161", "sdot": "\u22c5", "sect": "\u00a7", "shy": "\u00ad", "sigma": "\u03c3", "sigmaf": "\u03c2", "sim": "\u223c", "spades": "\u2660", "sub": "\u2282", "sube": "\u2286", "sum": "\u2211", "sup": "\u2283", "sup1": "\u00b9", "sup2": "\u00b2", "sup3": "\u00b3", "supe": "\u2287", "szlig": "\u00df", "tau": "\u03c4", "there4": "\u2234", "theta": "\u03b8", "thetasym": "\u03d1", "thinsp": "\u2009", "thorn": "\u00fe", "tilde": "\u02dc", "times": "\u00d7", "trade": "\u2122", "uArr": "\u21d1", "uacute": "\u00fa", "uarr": "\u2191", "ucirc": "\u00fb", "ugrave": "\u00f9", "uml": "\u00a8", "upsih": "\u03d2", "upsilon": "\u03c5", "uuml": "\u00fc", "weierp": "\u2118", "xi": "\u03be", "yacute": "\u00fd", "yen": "\u00a5", "yuml": "\u00ff", "zeta": "\u03b6", "zwj": "\u200d", "zwnj": "\u200c"};
const tagProperties={"a":{"block":false,"formatAsBlock":false,"preserve":false},"address":{"block":true,"formatAsBlock":false,"preserve":false},"annotation-xml":{"block":false,"formatAsBlock":true,"preserve":false},"applet":{"block":true,"formatAsBlock":true,"preserve":false},"area":{"block":false,"formatAsBlock":false,"preserve":false},"article":{"block":true,"formatAsBlock":true,"preserve":false},"aside":{"block":true,"formatAsBlock":true,"preserve":false},"b":{"block":false,"formatAsBlock":false,"preserve":false},"base":{"block":false,"formatAsBlock":false,"preserve":false},"basefont":{"block":false,"formatAsBlock":false,"preserve":false},"bgsound":{"block":false,"formatAsBlock":false,"preserve":false},"big":{"block":false,"formatAsBlock":false,"preserve":false},"blockquote":{"block":true,"formatAsBlock":true,"preserve":false},"body":{"block":true,"formatAsBlock":true,"preserve":false},"br":{"block":false,"formatAsBlock":false,"preserve":false},"button":{"block":false,"formatAsBlock":false,"preserve":false},"caption":{"block":true,"formatAsBlock":true,"preserve":false},"center":{"block":true,"formatAsBlock":true,"preserve":false},"code":{"block":false,"formatAsBlock":false,"preserve":false},"col":{"block":true,"formatAsBlock":true,"preserve":false},"colgroup":{"block":true,"formatAsBlock":true,"preserve":false},"dd":{"block":true,"formatAsBlock":true,"preserve":false},"desc":{"block":false,"formatAsBlock":true,"preserve":false},"details":{"block":true,"formatAsBlock":true,"preserve":false},"dialog":{"block":false,"formatAsBlock":true,"preserve":false},"dir":{"block":true,"formatAsBlock":true,"preserve":false},"div":{"block":true,"formatAsBlock":true,"preserve":false},"dl":{"block":true,"formatAsBlock":true,"preserve":false},"dt":{"block":true,"formatAsBlock":true,"preserve":false},"em":{"block":false,"formatAsBlock":false,"preserve":false},"embed":{"block":false,"formatAsBlock":false,"preserve":false},"fieldset":{"block":true,"formatAsBlock":true,"preserve":false},"figcaption":{"block":true,"formatAsBlock":true,"preserve":false},"figure":{"block":true,"formatAsBlock":true,"preserve":false},"font":{"block":false,"formatAsBlock":false,"preserve":false},"footer":{"block":true,"formatAsBlock":true,"preserve":false},"foreignObject":{"block":false,"formatAsBlock":true,"preserve":false},"form":{"block":true,"formatAsBlock":true,"preserve":false},"frame":{"block":true,"formatAsBlock":true,"preserve":false},"frameset":{"block":true,"formatAsBlock":true,"preserve":false},"h1":{"block":true,"formatAsBlock":false,"preserve":false},"h2":{"block":true,"formatAsBlock":false,"preserve":false},"h3":{"block":true,"formatAsBlock":false,"preserve":false},"h4":{"block":true,"formatAsBlock":false,"preserve":false},"h5":{"block":true,"formatAsBlock":false,"preserve":false},"h6":{"block":true,"formatAsBlock":false,"preserve":false},"head":{"block":true,"formatAsBlock":true,"preserve":false},"header":{"block":true,"formatAsBlock":true,"preserve":false},"hgroup":{"block":true,"formatAsBlock":true,"preserve":false},"hr":{"block":true,"formatAsBlock":true,"preserve":false},"html":{"block":true,"formatAsBlock":true,"preserve":false},"i":{"block":false,"formatAsBlock":false,"preserve":false},"img":{"block":false,"formatAsBlock":false,"preserve":false},"image":{"block":false,"formatAsBlock":true,"preserve":false},"input":{"block":false,"formatAsBlock":false,"preserve":false},"iframe":{"block":false,"formatAsBlock":false,"preserve":false},"keygen":{"block":false,"formatAsBlock":false,"preserve":false},"label":{"block":false,"formatAsBlock":false,"preserve":false},"li":{"block":true,"formatAsBlock":false,"preserve":false},"link":{"block":true,"formatAsBlock":true,"preserve":false},"listing":{"block":true,"formatAsBlock":true,"preserve":false},"main":{"block":true,"formatAsBlock":true,"preserve":false},"malignmark":{"block":false,"formatAsBlock":true,"preserve":false},"marquee":{"block":true,"formatAsBlock":true,"preserve":false},"math":{"block":false,"formatAsBlock":true,"preserve":false},"menu":{"block":true,"formatAsBlock":true,"preserve":false},"meta":{"block":true,"formatAsBlock":true,"preserve":false},"mglyph":{"block":false,"formatAsBlock":true,"preserve":false},"mi":{"block":false,"formatAsBlock":true,"preserve":false},"mo":{"block":false,"formatAsBlock":true,"preserve":false},"mn":{"block":false,"formatAsBlock":true,"preserve":false},"ms":{"block":false,"formatAsBlock":true,"preserve":false},"mtext":{"block":false,"formatAsBlock":true,"preserve":false},"nav":{"block":true,"formatAsBlock":true,"preserve":false},"nobr":{"block":false,"formatAsBlock":false,"preserve":false},"noframes":{"block":true,"formatAsBlock":true,"preserve":false},"noembed":{"block":false,"formatAsBlock":true,"preserve":false},"noscript":{"block":true,"formatAsBlock":true,"preserve":false},"object":{"block":false,"formatAsBlock":false,"preserve":false},"ol":{"block":true,"formatAsBlock":true,"preserve":false},"optgroup":{"block":false,"formatAsBlock":false,"preserve":false},"option":{"block":false,"formatAsBlock":false,"preserve":false},"p":{"block":true,"formatAsBlock":false,"preserve":false},"param":{"block":false,"formatAsBlock":false,"preserve":false},"plaintext":{"block":true,"formatAsBlock":true,"preserve":true},"pre":{"block":true,"formatAsBlock":false,"preserve":true},"rb":{"block":false,"formatAsBlock":false,"preserve":false},"rp":{"block":false,"formatAsBlock":false,"preserve":false},"rt":{"block":false,"formatAsBlock":false,"preserve":false},"rtc":{"block":false,"formatAsBlock":false,"preserve":false},"ruby":{"block":false,"formatAsBlock":false,"preserve":false},"s":{"block":false,"formatAsBlock":false,"preserve":false},"script":{"block":true,"formatAsBlock":false,"preserve":false},"section":{"block":true,"formatAsBlock":true,"preserve":false},"select":{"block":false,"formatAsBlock":false,"preserve":false},"source":{"block":false,"formatAsBlock":false,"preserve":false},"small":{"block":false,"formatAsBlock":false,"preserve":false},"span":{"block":false,"formatAsBlock":false,"preserve":false},"strike":{"block":false,"formatAsBlock":false,"preserve":false},"strong":{"block":false,"formatAsBlock":false,"preserve":false},"style":{"block":true,"formatAsBlock":false,"preserve":false},"sub":{"block":false,"formatAsBlock":false,"preserve":false},"summary":{"block":false,"formatAsBlock":false,"preserve":false},"sup":{"block":false,"formatAsBlock":false,"preserve":false},"table":{"block":true,"formatAsBlock":true,"preserve":false},"tbody":{"block":true,"formatAsBlock":true,"preserve":false},"template":{"block":true,"formatAsBlock":true,"preserve":false},"textarea":{"block":false,"formatAsBlock":false,"preserve":true},"tfoot":{"block":true,"formatAsBlock":true,"preserve":false},"td":{"block":true,"formatAsBlock":false,"preserve":false},"th":{"block":true,"formatAsBlock":false,"preserve":false},"thead":{"block":true,"formatAsBlock":true,"preserve":false},"title":{"block":true,"formatAsBlock":false,"preserve":true},"tr":{"block":true,"formatAsBlock":true,"preserve":false},"track":{"block":false,"formatAsBlock":false,"preserve":false},"tt":{"block":false,"formatAsBlock":false,"preserve":false},"u":{"block":false,"formatAsBlock":false,"preserve":false},"ul":{"block":true,"formatAsBlock":true,"preserve":false},"svg":{"block":false,"formatAsBlock":true,"preserve":false},"var":{"block":false,"formatAsBlock":false,"preserve":false},"wbr":{"block":false,"formatAsBlock":false,"preserve":false},"xmp":{"block":false,"formatAsBlock":true,"preserve":false},"x-custom":{"block":false,"formatAsBlock":true,"preserve":false}};

// Original CommonsText1.10.0 unescapeHtml4, followed by a complete HTML5 parser.
function unescapeHtml4(value) {
 return value.replace(/&(#(?:[xX][0-9a-fA-F]+|[0-9]+)|[A-Za-z][A-Za-z0-9]+);/g,(whole,name)=>{
  if(name[0]==='#')return String.fromCodePoint(name[1]==='x'||name[1]==='X'?parseInt(name.slice(2),16):parseInt(name.slice(1),10));
  return typeof html4[name]==='string'?html4[name]:whole;
 });
}
// Jsoup1.16.2 InHeadNoscript retains disallowed start tokens as literal
// character data; the HTML5 default instead leaves that insertion mode.
const booleanAttributes=["allowfullscreen", "async", "autofocus", "checked", "compact", "declare", "default", "defer", "disabled", "formnovalidate", "hidden", "inert", "ismap", "itemscope", "multiple", "muted", "nohref", "noresize", "noshade", "novalidate", "nowrap", "open", "readonly", "required", "reversed", "seamless", "selected", "sortable", "truespeed", "typemustmatch"];
class JsoupTitleParser extends Parser {
 constructor(options,source){
  super(options);this.source=source;this.cdataRanges=[];
  const tokenizer=this.tokenizer,original=tokenizer._stateMarkupDeclarationOpen.bind(tokenizer);
  tokenizer._stateMarkupDeclarationOpen=cp=>{
   const position=tokenizer.preprocessor.pos;
   if(source.startsWith('[CDATA[',position)){
    const end=source.indexOf(']]>',position+7);
    this.cdataRanges.push({start:position-2,end:end<0?source.length:end+3});
   }
   const saved=tokenizer.inForeignNode;tokenizer.inForeignNode=true;
   try{return original(cp);}finally{tokenizer.inForeignNode=saved;}
  };
 }
 startTokenText(token){
  let text='<'+this.rawName(token);
  for(const attr of token.attrs){
   const location=token.location?.attrs?.[attr.name];
   const raw=location?this.source.slice(location.startOffset,location.endOffset):attr.name;
   const name=/^[^\s=/>]+/.exec(raw)?.[0]||attr.name;
   if(booleanAttributes.includes(attr.name)&&(attr.value===''||attr.value.toLowerCase()===attr.name.toLowerCase()))text+=' '+name;
   else{
    const serialized=serializeOuter(defaultTreeAdapter.createElement('x','http://www.w3.org/1999/xhtml',[attr]));
    const segment=serialized.slice(2,serialized.lastIndexOf('></x>'));
    text+=' '+name+segment.slice(1+attr.name.length);
   }
  }
  return text+(token.selfClosing?'/>' : '>');
 }
 rawName(token,end=false){const raw=this.source.slice(token.location.startOffset,token.location.endOffset);const match=(end?new RegExp('^</\\s*([^\\s/>]+)'):new RegExp('^<\\s*([^\\s/>]+)')).exec(raw);return match?match[1]:token.tagName;}
 onStartTag(token){
  if(this.insertionMode===4&&!['html','basefont','bgsound','link','meta','noframes','style'].includes(token.tagName)){
   if(['head','noscript'].includes(token.tagName))return;
   this._insertCharacters({...token,chars:this.startTokenText(token)});return;
  }
  super.onStartTag(token);
 }
 onCharacter(token){if(this.insertionMode===4)this._insertCharacters(token);else super.onCharacter(token);}
 onEndTag(token){
  if(this.insertionMode===4&&token.tagName==='br'){this._insertCharacters({...token,chars:'</'+this.rawName(token,true)+'>'});return;}
  super.onEndTag(token);
 }
}
function parseTitle(source){const parser=new JsoupTitleParser({scriptingEnabled:false,sourceCodeLocationInfo:true},source);parser.tokenizer.write(source,true);return parser;}
function fragmentText(value){const root=parseFragment(value);let result='';function visit(node){if(node.nodeName==='#text')result+=node.value;for(const child of node.childNodes||[])visit(child);}visit(root);return result;}
// Traversal and whitespace predicates are bound to original Jsoup1.16.2's
// Element.TextAccumulator, preserveWhitespace and StringUtil bytecode.
export function wordPressTitleText(value) {
 const source=unescapeHtml4(value),parser=parseTitle(source),root=parser.document;let result='';
 const metadata=node=>tagProperties[node.tagName]||tagProperties['x-custom'];
 const lastSpace=()=>result.endsWith(' ');
 function appendText(value,preserve) {
  if(preserve){result+=value;return;}
  const stripLeading=lastSpace();let lastWhite=false,reachedNonWhite=false;
  for(const ch of value){
   const code=ch.codePointAt(0);
   if([32,9,10,12,13,160].includes(code)){
    if((stripLeading&&!reachedNonWhite)||lastWhite)continue;
    result+=' ';lastWhite=true;
   }else if(code!==8203&&code!==173){result+=ch;lastWhite=false;reachedNonWhite=true;}
  }
 }
 function visit(node,next,parents){
  if(node.nodeName==='#text'){
   if(parents.some(parent=>['script','style'].includes(parent.tagName)))return;
   const preserve=parents.slice(-6).some(parent=>metadata(parent).preserve);
   const location=node.sourceCodeLocation,raw=location?source.slice(location.startOffset,location.endOffset):'';
   if(location&&parser.cdataRanges.some(range=>range.start>=location.startOffset&&range.start<location.endOffset)){
    const pattern=/<!\[CDATA\[([\s\S]*?)(?:\]\]>|$)/g;let match,cursor=0;
    while((match=pattern.exec(raw))){appendText(fragmentText(raw.slice(cursor,match.index)),preserve);appendText(match[1],true);cursor=pattern.lastIndex;}
    appendText(fragmentText(raw.slice(cursor)),preserve);
   }else appendText(node.value,preserve);
   return;
  }
  if(node.tagName&&result&&(metadata(node).block||node.tagName==='br')&&!lastSpace())result+=' ';
  const children=node.tagName==='template'&&node.content?node.content.childNodes:node.childNodes||[];
  const nested=node.tagName?[...parents,node]:parents;
  for(let i=0;i<children.length;i++)visit(children[i],children[i+1],nested);
  if(node.tagName&&metadata(node).block&&next&&(next.nodeName==='#text'||(next.tagName&&!metadata(next).formatAsBlock))&&!lastSpace())result+=' ';
 }
 visit(root,null,[]);
 // java.lang.String.trim removes only code units<=U+0020.
 return result.replace(/^[\x00-\x20]+|[\x00-\x20]+$/g,'');
}
