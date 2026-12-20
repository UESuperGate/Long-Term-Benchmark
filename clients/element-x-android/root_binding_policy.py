"""Exact per-client trust-root binding for explicitly controlled SDK fixtures."""
import urllib.parse

def permitted_root_binding(value,sdk_version,allow_loopback_http=False):
 try:
  origin=urllib.parse.urlsplit(value or '')
  port=origin.port
 except ValueError:return False
 if not origin.hostname or origin.path or origin.query or origin.fragment or origin.username is not None or origin.password is not None or any(character.isspace() for character in (value or '')):return False
 if origin.scheme=='https':return True
 return bool(allow_loopback_http and sdk_version in ['26.05.6','26.08.19'] and origin.scheme=='http' and origin.hostname=='127.0.0.1' and (value or '').startswith('http://127.0.0.1:') and port is not None and 1<=port<=65535)
