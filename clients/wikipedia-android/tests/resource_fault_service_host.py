"""Start/stop only the uniquely owned controlled-resource HTTP process."""
import argparse,hashlib,json,pathlib,shutil,subprocess,sys,time,urllib.request
import psutil
ROOT=pathlib.Path(__file__).resolve().parents[3]
SCRIPT=pathlib.Path(__file__).with_name('resource_fault_service.py').resolve()

def stop_owned_service(directory):
    directory=pathlib.Path(directory).resolve()
    assert directory.is_relative_to(ROOT/'audits')
    info=json.loads((directory/'host-process.json').read_text(encoding='utf8'))
    if info.get('testStillRunning') is False:return json.loads((directory/'cleanup.json').read_text(encoding='utf8'))
    process=psutil.Process(info['pid']);command=process.cmdline()
    assert abs(process.create_time()-info['createdAt'])<.01
    assert pathlib.Path(process.cwd()).resolve()==ROOT and pathlib.Path(command[1]).resolve()==SCRIPT
    evidence=pathlib.Path(command[command.index('--evidence')+1]).resolve()
    assert evidence==directory
    process.terminate();process.wait(30)
    result={'pid':info['pid'],'ownershipVerified':True,'processAbsenceVerified':not psutil.pid_exists(info['pid'])}
    (directory/'cleanup.json').write_text(json.dumps(result,indent=2),encoding='utf8')
    assert result['processAbsenceVerified']
    info.update(testStillRunning=False,processAbsenceVerified=True,retentionReason='Test ended; owned HTTP service stopped')
    (directory/'host-process.json').write_text(json.dumps(info,indent=2),encoding='utf8')
    return result

def main():
    parser=argparse.ArgumentParser();parser.add_argument('--evidence',type=pathlib.Path,required=True);parser.add_argument('--stop',action='store_true');args=parser.parse_args()
    directory=args.evidence.resolve();assert directory.is_relative_to(ROOT/'audits')
    if args.stop:print(json.dumps(stop_owned_service(directory)));return
    assert not directory.exists()
    prefix=ROOT/'work'/('wikipedia-controlled-http-'+directory.name)
    with prefix.with_suffix('.stdout.log').open('wb') as stdout,prefix.with_suffix('.stderr.log').open('wb') as stderr:
        child=subprocess.Popen([sys.executable,str(SCRIPT),'--port','0','--evidence',str(directory)],cwd=ROOT,stdout=stdout,stderr=stderr,creationflags=subprocess.CREATE_NO_WINDOW)
    try:
        for _ in range(80):
            if child.poll() is not None:raise RuntimeError('Owned HTTP service exited during setup')
            if (directory/'service.json').exists():break
            time.sleep(.25)
        else:raise RuntimeError('Owned HTTP service did not publish its profile')
        service=json.loads((directory/'service.json').read_text(encoding='utf8'))
        profile={'pid':child.pid,'createdAt':psutil.Process(child.pid).create_time(),'script':str(SCRIPT),'scriptSha256':hashlib.sha256(SCRIPT.read_bytes()).hexdigest(),'port':service['port'],'windowHidden':True,'testStillRunning':True,'retentionReason':'Unfinished controlled-resource natural OS scheduler test'}
        (directory/'host-process.json').write_text(json.dumps(profile,indent=2),encoding='utf8')
        opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
        with opener.open('http://127.0.0.1:'+str(service['port'])+'/health',timeout=10) as response:data=json.load(response)
        assert data['networkMockOnly'] and data['resourceCount']==40
        assert data['exclusiveBind'] and data['sourceSha256']==profile['scriptSha256']
        assert data['exclusiveServerSourceSha256']==service['exclusiveServerSourceSha256']
        helper=SCRIPT.with_name('exclusive_http_server.py')
        assert hashlib.sha256(helper.read_bytes()).hexdigest()==data['exclusiveServerSourceSha256']
        (directory/'health-preflight.json').write_text(json.dumps(data,indent=2),encoding='utf8')
        shutil.copy2(SCRIPT,directory/'resource-service-startup-source.py')
        shutil.copy2(helper,directory/'exclusive-http-startup-source.py')
        profile.update(exclusiveBindVerified=True,healthSourceIdentityVerified=True,exclusiveServerSourceSha256=data['exclusiveServerSourceSha256'])
        (directory/'host-process.json').write_text(json.dumps(profile,indent=2),encoding='utf8')
        print(json.dumps({'pid':child.pid,'port':service['port'],'networkMockOnly':True,'resourceCount':40}))
    except BaseException:
        # This still owns the original Popen process handle, never a guessed PID.
        if child.poll() is None:child.terminate();child.wait(30)
        if directory.exists():(directory/'setup-cleanup.json').write_text(json.dumps({'ownedProcessEnded':child.poll() is not None,'pid':child.pid},indent=2),encoding='utf8')
        raise

if __name__=='__main__':main()
