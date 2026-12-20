"""Read an actual SDK-created authorization URI; never construct OAuth state."""
import re,urllib.parse

def sdk_authorization_uri(activity_dump,origin,known_client_ids):
 candidates=[]
 for match in re.finditer(r'(?:\bdat=|\bmUrl=)(https?://[^\s<>]+)',activity_dump):
  value=match.group(1).rstrip('}')
  try:
   parsed=urllib.parse.urlsplit(value);query=urllib.parse.parse_qs(parsed.query,strict_parsing=True)
   if (parsed.scheme+'://'+parsed.netloc)!=origin or parsed.path!='/oauth/authorize' or parsed.fragment:continue
   if query.get('redirect_uri')!=['io.element.android.debug:/'] or query.get('response_type')!=['code']:continue
   if len(query.get('client_id',[]))!=1 or query['client_id'][0] not in known_client_ids:continue
   if query.get('code_challenge_method')!=['S256'] or len(query.get('code_challenge',[]))!=1 or not re.fullmatch(r'[A-Za-z0-9_-]{43}',query['code_challenge'][0]):continue
   if len(query.get('state',[]))!=1 or not 16<=len(query['state'][0])<=512:continue
   if any(len(values)!=1 for values in query.values()):continue
   if value not in candidates:candidates.append(value)
  except ValueError:continue
 if len(candidates)!=1:raise ValueError('A unique unredacted actual SDK authorization intent is required')
 return candidates[0]
