"""Read-only, no-install official screenshot preflight under the device lease."""
import argparse,hashlib,json,re,shlex,struct,subprocess,sys,zlib
from pathlib import Path

ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
from ltb_paths import hdc_bin
from build_resource_limited_hap import available_mib

def png_dimensions(data):
    assert data[:8]==b'\x89PNG\r\n\x1a\n','Screenshot is not PNG'
    position=8;dimensions=None;ended=False
    while position<len(data):
        length=struct.unpack('>I',data[position:position+4])[0]
        kind=data[position+4:position+8];payload=data[position+8:position+8+length]
        crc=struct.unpack('>I',data[position+8+length:position+12+length])[0]
        assert len(payload)==length and zlib.crc32(kind+payload)&0xffffffff==crc,'PNG chunk CRC mismatch'
        if kind==b'IHDR':dimensions=struct.unpack('>II',payload[:8])
        if kind==b'IEND':ended=True
        position+=12+length
    assert ended and position==len(data) and dimensions and min(dimensions)>0,'Incomplete PNG'
    return dimensions

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--serial',default='127.0.0.1:15555')
    parser.add_argument('--evidence',required=True,type=Path)
    args=parser.parse_args();out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
    source=Path(__file__).read_bytes();(out/'runner-source.py').write_bytes(source)
    report={'passed':False,'readOnly':True,'packageInstalled':False,'sdkStarted':False,'deviceOperationsStarted':False,'remoteAbsenceVerified':False,'actualImageViewed':False,'cleanupErrors':[]}
    remote='/data/local/tmp/wp-feed-capture-'+hashlib.sha256(str(out).encode()).hexdigest()[:16]+'.png'
    attempted=False;before=None;records=[]
    def command(*args):
        cli=['shell',shlex.join(args[1:])] if args[0]=='shell' else list(args)
        result=subprocess.run([str(hdc_bin()),'-t',args_serial,*cli],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=45)
        records.append({'args':args,'stdout':result.stdout,'stderr':result.stderr,'exitCode':result.returncode})
        assert result.returncode==0 and '[Fail]' not in result.stdout,result.stdout+result.stderr
        return result.stdout
    def package_digest():
        value=command('shell','bm','dump','-a')
        packages=sorted(set(re.findall(r'(?<![\w.])[A-Za-z][A-Za-z0-9_]*(?:\.[A-Za-z0-9_]+)+(?![\w.])',value)))
        assert packages,'Full BM package enumeration is empty'
        report['enumeratedPackageCount']=len(packages)
        return hashlib.sha256(json.dumps(packages,separators=(',',':')).encode()).hexdigest()
    def save():
        (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
        (out/'commands.json').write_text(json.dumps(records,indent=2)+'\n',encoding='utf8')
    args_serial=args.serial
    report['availableMiBBeforeLease']=available_mib();save()
    if report['availableMiBBeforeLease']<2048:
        report['resourceDeferred']=True;save();return 2
    with lock_path('ltb-arkts-device-'+hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lease:
        flock(lease,LOCK_EX)
        try:
            report['availableMiBBeforeCapture']=available_mib()
            assert report['availableMiBBeforeCapture']>=2048,'Screenshot window resource gate'
            report['deviceOperationsStarted']=True;before=package_digest();report['packageBaselineSha256']=before
            assert 'ABSENT' in command('shell','sh','-c','test ! -e '+remote+' && echo ABSENT'),'Preserve preexisting remote screenshot'
            attempted=True
            command('shell','uitest','screenCap','-p',remote)
            command('file','recv',remote,str(out/'capture.png'))
            data=(out/'capture.png').read_bytes();width,height=png_dimensions(data)
            report.update(width=width,height=height,bytes=len(data),sha256=hashlib.sha256(data).hexdigest())
            assert command('shell','sha256sum',remote).split()[0]==report['sha256']
            report['transferredHashVerified']=True;report['capturePassed']=True
        except BaseException as error:report['error']=str(error)
        finally:
            if attempted:
                try:
                    command('shell','rm','-f',remote)
                    report['remoteAbsenceVerified']='ABSENT' in command('shell','sh','-c','test ! -e '+remote+' && echo ABSENT')
                    assert report['remoteAbsenceVerified'],'Own screenshot remains'
                except BaseException as error:report['cleanupErrors'].append(str(error))
            if before is not None:
                try:
                    report['packageBaselinePreserved']=package_digest()==before
                    assert report['packageBaselinePreserved'],'Read-only screenshot changed the package collection'
                except BaseException as error:report['cleanupErrors'].append(str(error))
            report['sourceUnchanged']=Path(__file__).read_bytes()==source
            report['passed']=bool(report.get('capturePassed') and report['remoteAbsenceVerified'] and report.get('packageBaselinePreserved') and report['sourceUnchanged'] and not report['cleanupErrors'])
            save()
    print(json.dumps({key:report.get(key) for key in ('passed','width','height','sha256','remoteAbsenceVerified','error')}))
    return 0 if report['passed'] else 1

if __name__=='__main__':sys.exit(main())
