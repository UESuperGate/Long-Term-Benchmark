"""Native system-network control plus cold-cache reader; no production test hook."""
from __future__ import annotations
import argparse, hashlib, json, re, shutil, subprocess, sys, time
from pathlib import Path
ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin
from ltb_arkts_ui import tap_control

def main():
    p = argparse.ArgumentParser(); p.add_argument('--evidence', type=Path, required=True); p.add_argument('--serial', default='127.0.0.1:10178'); p.add_argument('--permission-denied', action='store_true'); p.add_argument('--denied-project', type=Path);p.add_argument('--gallery',action='store_true');p.add_argument('--denied-build-proof',type=Path);p.add_argument('--article',default='Ada Lovelace');p.add_argument('--formula',action='store_true'); args = p.parse_args()
    if args.permission_denied and args.denied_project is None: p.error('--denied-project is required for a permission-denied regression')
    out = args.evidence.resolve(); out.mkdir(parents=True, exist_ok=True)
    hdc = str(hdc_bin()); bundle = 'org.wikipedia.harmony.baseline'; report = {'passed': False, 'agentResult': False, 'steps': [], 'networkUnavailableProven': False}
    test_source=Path(__file__).read_bytes();(out/'test-source.py').write_bytes(test_source);report['testSourceSha256']=hashlib.sha256(test_source).hexdigest()
    with lock_path('long-term-benchmark-full-build.lock').open('a+') as build_lock:
        flock(build_lock,LOCK_EX)
        production_hap=out/'production.hap';shutil.copyfile(ROOT/'clients/wikipedia-android/harmony/entry/build/default/outputs/default/entry-default-unsigned.hap',production_hap)
        hap=production_hap
        if args.permission_denied:
            hap=out/'network-denied.hap';shutil.copyfile(args.denied_project.resolve()/'entry/build/default/outputs/default/entry-default-unsigned.hap',hap)
        if args.denied_build_proof:
            proof=json.loads(args.denied_build_proof.read_text(encoding='utf8'));assert proof['productionCodeIdentical'] and proof['artifact']['sha256']==hashlib.sha256(hap.read_bytes()).hexdigest()
            shutil.copyfile(args.denied_build_proof,out/'network-denied-build.json')
    def command(*v):
        r = subprocess.run([hdc, '-t', args.serial, *v], capture_output=True, text=True, encoding='utf8', errors='replace', timeout=60)
        if r.returncode or '[Fail]' in r.stdout: raise RuntimeError(r.stdout + r.stderr)
        return r.stdout
    def dump(name):
        for attempt in range(5):
            response=command('shell','uitest','dumpLayout');match=re.search(r'/data/\S+\.json',response)
            if match:break
            (out/(name+'-dump-warning-'+str(attempt)+'.txt')).write_text(response,encoding='utf8');time.sleep(1)
        if not match:raise RuntimeError('UI hierarchy unavailable after five attempts')
        remote=match.group()
        text = command('shell', 'cat', remote); (out / (name + '.json')).write_text(text, encoding='utf8'); return text
    def tap(control, name, text=None):
        wait(control,name+'-available')
        for attempt in range(3):
            result = tap_control(hdc, args.serial, control, name, out / (name + '-before-'+str(attempt)+'.json'), action_type='inputText' if text is not None else 'click', text_value=text or '', replace_text=text is not None, hide_keyboard=text is not None)
            report['steps'].append(result)
            if result['performed'] or result.get('found'):break
            time.sleep(1)
        assert result['performed'], result; time.sleep(.5)
    def wait(control, name, timeout=60):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            text = dump(name)
            if control in text: return text
            time.sleep(1)
        raise AssertionError('Timed out: ' + control)
    def capture(name):
        command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wikipedia-network.png'); command('file', 'recv', '/data/local/tmp/wikipedia-network.png', str(out / (name + '.png')))
    def attributes(payload):
        def walk(node):
            yield node.get('attributes',{})
            for child in node.get('children',[]):yield from walk(child)
        return list(walk(json.loads(payload)))
    def reveal(control,name):
        for attempt in range(16):
            rows=attributes(dump(name+'-'+str(attempt)))
            target=next((r for r in rows if r.get('id')==control),None)
            if target and target.get('visible')=='true':
                b=list(map(int,re.findall(r'-?\d+',target.get('bounds',''))))
                if len(b)==4 and b[3]>b[1] and b[2]>b[0]:return
            scroll=next(r for r in rows if r.get('type')=='Scroll' and r.get('visible')=='true')
            x1,y1,x2,y2=map(int,re.findall(r'-?\d+',scroll['bounds']))
            command('shell','uitest','uiInput','swipe',str((x1+x2)//2),str(y2-120),str((x1+x2)//2),str(y1+120),'600')
        raise AssertionError('Could not reveal '+control)
    def panel():
        command('shell', 'uitest', 'uiInput', 'swipe', '950', '40', '950', '1300', '700'); wait('transition_toggleair_plane', 'network-panel')
    with lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock, LOCK_EX); toggled = False
        try:
            report['artifact'] = {'sha256': hashlib.sha256(hap.read_bytes()).hexdigest(), 'bytes': hap.stat().st_size}
            assert 'successfully' in command('install', '-r', str(hap))
            command('shell', 'aa', 'force-stop', bundle); command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility'); wait('home-search', 'launch')
            if args.permission_denied:
                info = command('shell', 'bm', 'dump', '-n', bundle)
                (out / 'installed-bundle.json').write_text(info, encoding='utf8')
                assert 'ohos.permission.INTERNET' not in info, 'OS still granted Internet permission'
                report['networkControl'] = 'OS Internet permission removed; byte-identical production code'
            else:
                panel(); dump('network-before'); capture('network-before')
                tap('transition_toggleair_plane', 'network-airplane-toggle'); toggled = True
                dump('network-disabled'); capture('network-disabled'); command('shell', 'uitest', 'uiInput', 'keyEvent', 'Back')
            tap('nav-search', 'network-probe-search'); tap('search-input', 'network-probe-query', 'Jupiter')
            deadline = time.monotonic() + 65
            while time.monotonic() < deadline:
                text = dump('network-probe-result')
                if 'error-message' in text: report['networkUnavailableProven'] = True; break
                if 'article-en-Jupiter' in text: report['networkUnavailableProven'] = False; break
                time.sleep(2)
            command('shell', 'aa', 'force-stop', bundle); command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility'); wait('home-search', 'cold-restart')
            tap('nav-saved', 'saved'); tap('list-0', 'saved-default'); reveal('saved-en-'+args.article,'saved-visible');tap('saved-en-'+args.article,'offline-open')
            wait('reader-offline', 'offline-marker'); wait(args.article.split()[0], 'offline-body'); capture('reader-offline')
            tap('reader-find', 'offline-find'); tap('reader-find-input', 'offline-find-query', args.article.split()[0])
            text = wait('reader-find-count', 'offline-find-result'); time.sleep(2); text = dump('offline-find-final')
            assert re.search(r'"text"\s*:\s*"[1-9][0-9]* / [1-9][0-9]*"', text)
            report['cachedReaderPassed'] = True
            if args.formula:
                tap('reader-find','formula-close-find');tap('reader-contents','formula-contents');tap('reader-section-1','formula-number-theory')
                for index in range(5):
                    rows=attributes(dump('formula-page-'+str(index)));capture('formula-page-'+str(index))
                    web=next(r for r in rows if r.get('id')=='article-web');x1,y1,x2,y2=map(int,re.findall(r'-?\d+',web['bounds']))
                    command('shell','uitest','uiInput','swipe',str((x1+x2)//2),str(y2-100),str((x1+x2)//2),str(y1+220),'600');time.sleep(1)
                report['formulaScreenshotsCaptured']=True;report['formulaVisualAcceptance']='pending manual inspection of Number theory screenshots'

            if args.gallery:
                tap('reader-find','offline-find-close');tap('reader-contents','offline-gallery-contents');tap('reader-introduction','offline-gallery-introduction');wait('reader-lead-image','offline-lead-visible')
                tap('reader-lead-image','offline-gallery-open');wait('gallery-image','offline-gallery-image');wait('gallery-license','offline-gallery-license');capture('offline-gallery')
                tap('gallery-next','offline-gallery-next');wait('gallery-license','offline-gallery-next-license');capture('offline-gallery-next')
                report['galleryPermissionDeniedPassed']=True
            report['passed'] = report['networkUnavailableProven']
        except Exception as e:
            report['error'] = str(e)
            try: dump('failure')
            except Exception: pass
            raise
        finally:
            if toggled:
                panel(); tap('transition_toggleair_plane', 'network-airplane-restore'); dump('network-restored'); capture('network-restored'); command('shell', 'uitest', 'uiInput', 'keyEvent', 'Back'); report['networkToggleRestored'] = True
            command('shell', 'aa', 'force-stop', bundle)
            if args.permission_denied:
                assert 'successfully' in command('install', '-r', str(production_hap))
                report['productionPackageRestored'] = 'ohos.permission.INTERNET' in command('shell', 'bm', 'dump', '-n', bundle)
                assert report['productionPackageRestored']
            (out / 'report.json').write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding='utf8')
    print(json.dumps(report, ensure_ascii=False))

if __name__ == '__main__': main()
