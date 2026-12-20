"""One owned private-Reader round: explicit CA/proxy assembly, freeze, real UI, cleanup.

Call a native round only in an allocated SDK+device window. Host preflight never
builds or touches a device; its temporary service keys are still removed on exit.
"""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import socket
import subprocess
import sys
import time
from build_resource_limited_hap import available_mib
from reader_private_media_fixture import private_media_fixture

ROOT=Path(__file__).resolve().parents[3]


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--project',type=Path,required=True)
    parser.add_argument('--evidence',type=Path,required=True)
    parser.add_argument('--bundle',required=True)
    parser.add_argument('--serial',default='127.0.0.1:15555')
    parser.add_argument('--legacy',action='store_true')
    parser.add_argument('--host-preflight',action='store_true')
    parser.add_argument('--native-signal',type=Path,help='After building, wait without a device lease for the coordinator to release this round')
    parser.add_argument('--signal-timeout-seconds',type=int,default=1800)
    args=parser.parse_args()
    project=args.project.resolve();out=args.evidence.resolve()
    signal=args.native_signal.resolve() if args.native_signal else None
    if signal:
        assert not args.host_preflight and signal.parent==ROOT/'work' and signal.name.startswith('wordpress-parallel-reader-private-') and not signal.exists()
        assert 1<=args.signal_timeout_seconds<=3600
    assert project.parent==ROOT/'_sources' and project.name.startswith('wordpress-parallel-reader-private-') and not project.exists()
    out.mkdir(exist_ok=False,parents=True)
    report={'passed':False,'agentResult':False,'hostOnly':args.host_preflight,'nativeClientPassed':False,
        'wholeReaderDomainAccepted':False,'phase':'resource-preflight','service':{},'cleanupErrors':[]}
    started=time.monotonic();live_service={};ports=[]
    # Bind the executed round to startup bytes, not files read after a long
    # coordinator wait. Completed prior reports and candidates stay immutable.
    source_bytes={name:Path(__file__).with_name(name).read_bytes() for name in
        ('reader_private_harmony.py','reader_private_media_fixture.py','cloud_account_harmony.py','reader_harmony_scenario.py','cloud_account_fixture.py','prepare_jetpack_integration.py')}
    report['sourceHashes']={name:hashlib.sha256(raw).hexdigest() for name,raw in source_bytes.items()}
    for name,raw in source_bytes.items():(out/name).write_bytes(raw)
    def sources_unchanged():
        return all(Path(__file__).with_name(name).read_bytes()==raw for name,raw in source_bytes.items())
    def save():(out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
    def observe_cloud(service):live_service.clear();live_service.update(service)
    def active_token(token):
        checker=live_service.get('isActiveToken')
        return checker is not None and checker(token)
    try:
        report['availableMiBBeforeLaunch']=available_mib()
        report['minimumAvailableMiB']=1024 if args.host_preflight else 2816
        if report['availableMiBBeforeLaunch']<report['minimumAvailableMiB']:
            report['resourceDeferred']=True;save()
            print(json.dumps({'passed':False,'resourceDeferred':True,'nativeClientPassed':False}))
            return 3
        with private_media_fixture(active_token,report['service'],logical_port=443) as media:
            ports=[media['tlsPort'],media['proxyPort']]
            report['listenerPorts']=ports
            report['logicalMediaOrigin']=media['origin']
            report['proxyPort']=media['proxyPort']
            report['ephemeralPortBoundary']='Both host listeners bind exclusively before the profile is produced; proxy port is round-scoped, not a persistent reserved port.'
            ca=out/'public-ca.pem';ca.write_text(media['caPem'],encoding='ascii')
            prepare=[sys.executable,str(ROOT/'clients/wordpress-android/tests/prepare_jetpack_integration.py'),
                '--output',str(project),'--feature','cloud-account-base' if args.legacy else 'cloud-account',
                '--reader','--bundle',args.bundle,'--reader-media-origin',media['origin'],
                '--reader-media-proxy',media['proxyOrigin'],'--reader-media-ca',str(ca)]
            report['prepareCommand']=prepare;report['phase']='preparing';save()
            result=subprocess.run(prepare,cwd=ROOT,capture_output=True,text=True,encoding='utf-8',timeout=60)
            (out/'prepare.log').write_text(result.stdout+result.stderr,encoding='utf-8')
            assert result.returncode==0,'Private media assembly failed; log retained'
            profile=(project/'entry/src/main/ets/core/ProductProfile.ts').read_text(encoding='utf-8')
            assert json.dumps(media['caPem']) in profile and json.dumps(media['proxyOrigin']) in profile
            assert 'PRIVATE KEY' not in profile
            report['project']=str(project);report['profileSha256']=hashlib.sha256(profile.encode()).hexdigest()
            if args.host_preflight:
                report['passed']=True;report['phase']='host-preflight-complete'
                report['preparedCandidateDeviceRunnable']=False
                report['preflightBoundary']='Configuration/source preparation only. The ended preflight deletes its TLS keys; never reuse this unbuilt candidate for a later device run.'
            else:
                report['phase']='building-before-device-lease';save()
                command=[sys.executable,str(ROOT/'clients/wordpress-android/tests/build_resource_limited_hap.py'),
                    '--project',str(project),'--evidence',str(out/'build'),'--min-available-mib','2816']
                with (out/'build-wrapper.log').open('w',encoding='utf-8') as log:
                    result=subprocess.run(command,cwd=ROOT,stdout=log,stderr=subprocess.STDOUT)
                assert result.returncode==0,'Private Reader HAP did not build; retained report'
                if signal:
                    value=hashlib.sha256((str(out)+str(time.time_ns())).encode()).hexdigest()[:24]
                    report['phase']='waiting-native-window-no-device-lease'
                    report['nativeSignal']={'path':str(signal),'value':value,'timeoutSeconds':args.signal_timeout_seconds,'deviceLeaseHeld':False}
                    save();deadline=time.monotonic()+args.signal_timeout_seconds
                    while not signal.exists() and time.monotonic()<deadline:time.sleep(.5)
                    assert signal.exists(),'Native window was not released within this round; no device operation started'
                    raw=signal.read_bytes()
                    assert raw.decode('utf-8-sig').strip()==value, 'Unexpected preexisting/changed native release input preserved'
                    assert signal.read_bytes()==raw
                    signal.unlink();report['nativeSignal']['consumed']=True
                    report['nativeSignal']['absenceVerified']=not signal.exists()
                report['startupInputsUnchangedBeforeNative']=sources_unchanged()
                assert report['startupInputsUnchangedBeforeNative'],'Live harness changed after startup; native round refused'
                report['phase']='frozen-then-native';save()
                # The existing runner independently freezes receipt/all sources/
                # HAP before taking its original device hash lock. All normal
                # app/mapping/ANR/credential cleanup stays in its finally path.
                import cloud_account_harmony
                previous_argv=sys.argv
                sys.argv=[str(Path(cloud_account_harmony.__file__)),'--project',str(project),'--evidence',str(out/'native'),
                    '--serial',args.serial,'--insights','--calendar-popular','--system-format','--latest-post','--reader','--reader-private-media']
                if args.legacy:sys.argv.append('--legacy')
                try:
                    result=cloud_account_harmony.main({**media,'evidence':report['service'],'onCloudService':observe_cloud})
                finally:sys.argv=previous_argv
                native=json.loads((out/'native/report.json').read_text(encoding='utf-8'))
                report['nativeClientPassed']=result==0 and native['passed']
                report['nativeCleanup']={name:native.get(name) for name in ('uninstalled','absenceVerified','processAbsenceVerified','ownedANRDialogAbsent','temporaryUiDumpRemoved','cleanupErrors','mediaReverseMapping')}
                assert report['nativeClientPassed'] and native.get('readerPrivateBearerTlsUiPassed') and native.get('readerPrivateCancellationUiPassed'),'Private Reader native round failed'
                report['passed']=True
    except BaseException as error:
        report['error']=str(error)
    finally:
        live_service.clear()
        if signal and report.get('nativeSignal'):
            try:
                if signal.exists():
                    raw=signal.read_bytes()
                    if raw.decode('utf-8-sig').strip()==report['nativeSignal']['value']:
                        assert signal.read_bytes()==raw;signal.unlink()
                    else:report['nativeSignal']['unexpectedInputPreserved']=True
                report['nativeSignal']['absenceVerified']=not signal.exists()
                if not report['nativeSignal']['absenceVerified']:
                    report['passed']=False;report['cleanupErrors'].append('Unrecognized native signal input preserved for coordinator')
            except BaseException as error:
                report['passed']=False;report['cleanupErrors'].append('native signal: '+str(error))
        absence=[]
        for port in ports:
            try:
                with socket.socket() as probe:absence.append(probe.connect_ex(('127.0.0.1',port))!=0)
            except OSError:absence.append(False)
        report['listenerAbsenceVerified']=bool(absence) and all(absence)
        if ports and not(report['listenerAbsenceVerified'] and report['service'].get('serverStopped') and report['service'].get('privateInputsRemoved') and not report['service'].get('cleanupErrors')):
            report['passed']=False;report['cleanupErrors'].append('Private media service/credential cleanup incomplete')
        report['startupInputsUnchangedAtExit']=sources_unchanged()
        if not report['startupInputsUnchangedAtExit']:
            report['passed']=False;report['inputBindingError']='Live harness changed; original startup bytes preserved'
        report['seconds']=round(time.monotonic()-started,3);report['phase']='finished';save()
    print(json.dumps({name:report.get(name) for name in ('passed','hostOnly','nativeClientPassed','listenerAbsenceVerified','error')}))
    return 0 if report['passed'] else 1


if __name__=='__main__':sys.exit(main())
