"""Reuse the real vendor HTTP/REST facade with an isolated persistent PHP backend."""
import argparse
import importlib.util
from pathlib import Path
import subprocess
import sys
from fastcgi_vendor_probe import fastcgi_request,verify,VENDOR,PHP,ROOT
import json

parser=argparse.ArgumentParser();parser.add_argument('--service',type=Path,required=True);parser.add_argument('--port',type=int,required=True);args=parser.parse_args()
assert 1024<args.port<65536
service=json.loads(args.service.read_text());verify(service)
spec=importlib.util.spec_from_file_location('ltb_real_vendor_http_host',ROOT/'scripts/serve_integration_php.py')
host=importlib.util.module_from_spec(spec);spec.loader.exec_module(host)
original_run=subprocess.run
def vendor_run(command,**kwargs):
    if command and Path(command[0]).resolve()==PHP.resolve():
        environment=kwargs['env'];filename=Path(environment['SCRIPT_FILENAME']).resolve()
        assert filename.is_relative_to(VENDOR.resolve()),'Refuse PHP execution outside this MediaWiki root'
        try:
            status,stdout,stderr=fastcgi_request(service['port'],environment,kwargs.get('input',b''),kwargs.get('timeout',120))
            return subprocess.CompletedProcess(command,status,stdout,stderr)
        except TimeoutError as error:raise subprocess.TimeoutExpired(command,kwargs.get('timeout',120)) from error
        except (ConnectionError,OSError):
            return subprocess.CompletedProcess(command,1,b'Status: 502 Bad Gateway\r\nContent-Type: text/plain\r\n\r\nPersistent vendor backend unavailable',b'')
    return original_run(command,**kwargs)
host.subprocess.run=vendor_run
sys.argv=[str(ROOT/'scripts/serve_integration_php.py'),'--root',str(VENDOR),'--php',str(PHP),'--port',str(args.port)]
host.main()
