import { htmlText } from './WikiModel';

export interface AuthField { type?:string; label?:string; help?:string; value?:string; optional?:boolean; sensitive?:boolean; }
export interface AuthRequest { id?:string; provider?:string; fields?:Record<string,AuthField>; metadata?:{type?:string;mime?:string;}; }
export interface AuthChallenge { kind:string; captchaId:string; imageUrl:string; question:string; }
export interface AuthSubmission { username:string; password:string; token?:string; kind?:string; code?:string; retype?:string; captchaId?:string; captchaWord?:string; }
export interface RegistrationInfo { token:string; challenge:AuthChallenge; }
export interface RegistrationSubmission { username:string; password:string; retype:string; email?:string; token:string; captchaId?:string; captchaWord?:string; }
export interface UsernameAvailability {available:boolean;message:string;}
export interface RegistrationUser {name:string;cancreate?:boolean;cancreateerror?:{key?:string;message?:string;html?:string;}[];}

export function registrationParameters(value:RegistrationSubmission):Record<string,string> {
  if(!value.username.trim() || !value.password)throw new Error('Enter your username and password');
  if(value.password!==value.retype)throw new Error('Passwords do not match');
  if(value.password.toLowerCase()===value.username.trim().toLowerCase())throw new Error('Password must differ from username');
  if(!value.token)throw new Error('Registration token is missing');
  const params:Record<string,string>={action:'createaccount',createmessageformat:'html',username:value.username.trim(),password:value.password,retype:value.retype,createtoken:value.token,createreturnurl:'https://www.wikipedia.org'};
  if(value.email?.trim())params.email=value.email.trim();
  if(value.captchaId){if(!value.captchaWord?.trim())throw new Error('Enter the CAPTCHA response');params.captchaId=value.captchaId;params.captchaWord=value.captchaWord.trim();}
  else if(value.captchaWord?.trim())params.captchaWord=value.captchaWord.trim();
  return params;
}

export function authChallenge(requests:AuthRequest[],origin:string):AuthChallenge {
  const empty:AuthChallenge={kind:'unsupported',captchaId:'',imageUrl:'',question:''};
  for(const request of requests){
    const id=request.id || '';
    if(id.endsWith('TOTPAuthenticationRequest'))return Object.assign({},empty,{kind:'totp'});
    if(id.endsWith('EmailAuthAuthenticationRequest'))return Object.assign({},empty,{kind:'email'});
    if(id.endsWith('PasswordAuthenticationRequest'))return Object.assign({},empty,{kind:'password-reset'});
    if(id.endsWith('TwoFactorModuleSelectAuthenticationRequest'))return Object.assign({},empty,{kind:'module'});
  }
  for(const request of requests){
    const fields=request.fields,id=fields?.captchaId?.value;
    if(id){
      // Pinned Android's CaptchaResult supports the MediaWiki image endpoint.
      // Text challenges may supply a question instead; never infer an answer.
      const textChallenge=request.metadata?.mime==='text/plain';
      return {kind:'captcha',captchaId:id,imageUrl:textChallenge?'':origin+'/w/index.php?title=Special:Captcha/image&wpCaptchaId='+encodeURIComponent(id),question:htmlText(textChallenge?(fields?.captchaInfo?.value || fields?.captchaInfo?.label || ''):(fields?.captchaWord?.label || ''))};
    }
  }
  return empty;
}

export function authParameters(value:AuthSubmission,token:string):Record<string,string> {
  const kind=value.kind || 'password';
  if(!['password','captcha','password-reset','totp','email'].includes(kind))throw new Error('Unsupported authentication step');
  const params:Record<string,string>={action:'clientlogin',logintoken:token,rememberMe:''};
  if(value.username)params.username=value.username;
  if(value.password)params.password=value.password;
  if(kind==='totp'||kind==='email'){
    if(!value.code?.trim())throw new Error('Enter your authentication code');
    params.logincontinue='1';params[kind==='totp'?'OATHToken':'token']=value.code.trim();
  }else{
    params.loginreturnurl='https://www.wikipedia.org';
    if(!value.username.trim() || !value.password)throw new Error('Enter your username and password');
    if(kind==='password-reset'){
      if(value.password!==value.retype)throw new Error('Passwords do not match');
      params.retype=value.retype || '';
    }
    if(kind==='captcha'){
      if(!value.captchaId || !value.captchaWord?.trim())throw new Error('Enter the CAPTCHA response');
      params.captchaId=value.captchaId;params.captchaWord=value.captchaWord.trim();
    }
  }
  return params;
}
