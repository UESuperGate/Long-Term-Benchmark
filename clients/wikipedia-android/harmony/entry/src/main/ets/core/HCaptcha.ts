// Endpoint defaults from pinned HCaptchaHelper.kt; JS wiring from SDK 4.4.0.
// No credentials enter this document. Tokens stay in memory and never in URLs.
export function hcaptchaHtml(language:string,dark:boolean):string {
  const configuration={sitekey:'e11698d6-51ca-4980-875c-72309c6678cc',theme:dark?'dark':'light',size:'invisible',hl:language};
  const query:Record<string,string>={render:'explicit',onload:'wikiCaptchaLoaded',recaptchacompat:'off',hl:language,host:'meta.wikimedia.org',sentry:'false',endpoint:'https://hcaptcha.wikimedia.org',assethost:'https://assets-hcaptcha.wikimedia.org',imghost:'https://imgs-hcaptcha.wikimedia.org',reportapi:'https://report-hcaptcha.wikimedia.org'};
  const src='https://assets-hcaptcha.wikimedia.org/1/api.js?'+Object.keys(query).map(key=>encodeURIComponent(key)+'='+encodeURIComponent(query[key])).join('&');
  return '<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1"><style>body{margin:0;background:'+ (dark?'#202122':'#fff')+';color:'+(dark?'#eaecf0':'#202122')+';font:16px sans-serif}#status{padding:12px}</style></head><body><div id="captcha"></div><p id="status">Loading verification…</p><script>'+ 
    'window.wikiCaptchaResult={status:"loading",token:"",message:""};function result(status,token,message){window.wikiCaptchaResult={status:status,token:token,message:message};document.getElementById("status").textContent=message;}'+
    'window.wikiCaptchaLoaded=function(){try{var config='+JSON.stringify(configuration).replace(/</g,'\\u003c')+';config.callback=function(token){result("complete",token,"Verification complete. Continue to create your account.");};config["expired-callback"]=function(){result("expired","","Verification expired. Retry verification.");};config["chalexpired-callback"]=config["expired-callback"];config["close-callback"]=function(){result("closed","","Verification closed. Retry verification.");};config["error-callback"]=function(){result("error","","Verification unavailable. Retry verification.");};var widget=hcaptcha.render("captcha",config);result("ready","","Complete the verification.");hcaptcha.execute(widget);}catch(e){result("error","","Verification unavailable. Retry verification.");}};'+
    'var script=document.createElement("script");script.src='+JSON.stringify(src)+';script.async=true;script.onerror=function(){result("error","","Verification could not load. Check your connection and retry.");};document.head.appendChild(script);</script></body></html>';
}
export interface CaptchaResult { status:string;token:string;message:string; }
export function captchaResult(raw:string):CaptchaResult {
  let decoded:CaptchaResult|string=JSON.parse(raw) as CaptchaResult|string;
  if(typeof decoded==='string')decoded=JSON.parse(decoded) as CaptchaResult;
  if(!decoded || typeof decoded.status!=='string' || typeof decoded.token!=='string' || typeof decoded.message!=='string')throw new Error('Verification response is unavailable');
  if(decoded.status!=='complete' || !decoded.token || decoded.token.length>32768)throw new Error(decoded.message || 'Complete the verification first');
  return decoded;
}
