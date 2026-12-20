"""Native WordPress regression using the complete pinned Android client."""
import argparse,hashlib,json,os,pathlib,re,shlex,subprocess,sys,time,urllib.error,urllib.request,xml.etree.ElementTree as ET,xmlrpc.client
ROOT=pathlib.Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_paths import android_sdk
from ltb_filelock import LOCK_EX,flock,lock_path
p=argparse.ArgumentParser();p.add_argument('--build-report',type=pathlib.Path,required=True);p.add_argument('--evidence',type=pathlib.Path,required=True);p.add_argument('--serial',default='emulator-5554');p.add_argument('--probe',action='store_true');p.add_argument('--valid-only',action='store_true');p.add_argument('--self-hosted',action='store_true');p.add_argument('--launch-only',action='store_true');a=p.parse_args()
if a.launch_only and (a.probe or a.valid_only or a.self_hosted):p.error('--launch-only is a separate native smoke check')
isolated_probe=a.launch_only or (a.probe and not a.self_hosted)
receipt=json.loads(a.build_report.read_text(encoding='utf8'))
package=receipt.get('applicationId','org.wordpress.android')
if a.launch_only:
    assert not receipt.get('controlledCloud') and package in ('org.wordpress.android','com.jetpack.android.beta')
else:
    assert package=='org.wordpress.android'
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False);adb=str(android_sdk()/'platform-tools/adb.exe')
password='' if a.launch_only else (ROOT/'_sources/integration-services/private/wordpress-admin-password.txt').read_text().strip()
report={'passed':False,'agentResult':False,'platform':'android','kind':'native-original-launch' if a.launch_only else 'real-vendor-service-native-ui','steps':[],'probeOnly':isolated_probe}
def safe(text):return text.replace(password,'[redacted]') if password else text
def command(*values,timeout=60):
    args=[adb,'-s',a.serial,*values] if values[0]!='shell' else [adb,'-s',a.serial,'shell',shlex.join(values[1:])]
    r=subprocess.run(args,capture_output=True,text=True,encoding='utf8',errors='replace',timeout=timeout)
    if r.returncode:raise RuntimeError(safe(r.stdout+r.stderr))
    return r.stdout
def dump(name):
    remote='/data/local/tmp/wordpress-client-'+str(os.getpid())+'.xml'
    for attempt in range(8):
        try:
            command('shell','rm','-f',remote);command('shell','uiautomator','dump',remote);time.sleep(.4);raw=command('shell','cat',remote);tree=ET.fromstring(raw);(out/(name+'.xml')).write_text(safe(raw),encoding='utf8');return tree
        except Exception:
            if attempt==7:raise
            time.sleep(1.2)
def found(tree,value):return [n for n in tree.iter('node') if value in [n.get('resource-id'),n.get('text'),n.get('content-desc')] and n.get('enabled')=='true']
def wait(value,name,timeout=60,keep_package=None):
    deadline=time.monotonic()+timeout
    while time.monotonic()<deadline:
        if keep_package:
            try:
                pkgs={n.get('package') for n in dump(name+'-fg').iter('node')}
                if keep_package not in pkgs:
                    command('shell','am','start','-n',report.get('launchActivity') or (keep_package+'/.ui.WPLaunchActivity'))
            except Exception:pass
        tree=dump(name);items=found(tree,value)
        if items:return items
        time.sleep(1)
    raise AssertionError('Timed out: '+value)
def tap(value,name,text=None):
    nodes=wait(value,name+'-before');assert len(nodes)==1,(value,len(nodes));node=nodes[0]
    if text is not None:
        inputs=[n for n in node.iter('node') if n.get('class')=='android.widget.EditText'];assert len(inputs)==1,(value,len(inputs));node=inputs[0]
    x1,y1,x2,y2=map(int,re.findall(r'\d+',node.get('bounds')));assert x2>x1 and y2>y1;command('shell','input','tap',str((x1+x2)//2),str((y1+y2)//2));time.sleep(.4)
    if text is not None:
        command('shell','input','keycombination','113','29');command('shell','input','keyevent','67');command('shell','input','text',text.replace(' ','%s'))
        ime=command('shell','dumpsys','input_method')
        if 'mInputShown=true' in ime or 'mIsInputViewShown=true' in ime:command('shell','input','keyevent','4')
    report['steps'].append({'name':name,'selector':value,'bounds':node.get('bounds'),'realUi':True,'input':text is not None});time.sleep(.7)
def capture(name):command('shell','screencap','-p','/sdcard/wordpress-client.png');command('pull','/sdcard/wordpress-client.png',str(out/(name+'.png')))
def neutralize_competitors():
    if isolated_probe:return
    # Element X and other migration clients steal the foreground via invites/push.
    for other in ['org.wikipedia.integration','org.wikipedia.alpha','org.wikipedia',
                  'io.element.android.x.debug','io.element.android.x','im.vector.app',
                  'org.thoughtcrime.securesms','org.mozilla.firefox']:
        try:command('shell','am','force-stop',other)
        except Exception:pass
    try:command('shell','pm','disable-user','--user','0','io.element.android.x.debug')
    except Exception:pass
def start():
    neutralize_competitors()
    command('shell','am','force-stop',package)
    activity=command('shell','cmd','package','resolve-activity','--brief','-c','android.intent.category.LAUNCHER',package).strip().splitlines()[-1]
    assert '/' in activity;report['launchActivity']=activity;result=command('shell','am','start','-W','-n',activity);assert 'Error:' not in result;time.sleep(5)
    deadline=time.monotonic()+60
    while time.monotonic()<deadline:
        neutralize_competitors()
        tree=dump('startup');pkgs={n.get('package') for n in tree.iter('node')}
        if package not in pkgs:
            try:command('shell','am','start','-n',activity)
            except Exception:pass
            time.sleep(1);continue
        if any(found(tree,value) for value in ['Enter your existing site address','Log in','Get started','Continue with WordPress.com','Log in or sign up with WordPress.com']):
            return tree
        time.sleep(1)
    raise AssertionError('WordPress launch UI did not appear')
def characterize_blocker():
    # Use 127.0.0.1: LoginSiteAddressValidator rejects bare "localhost" as incomplete.
    site='http://127.0.0.1:18767/blog'
    try:
        urllib.request.urlopen('https://public-api.wordpress.com/rest/v1.1/connect/site-info/?url='+urllib.parse.quote(site,safe=''),timeout=20)
        report['wordpressDotComSiteInfo']={'status':'unexpected-success'}
    except urllib.error.HTTPError as error:
        body=error.read()[:400].decode('utf8','replace');report['wordpressDotComSiteInfo']={'status':error.code,'body':safe(body),'unreachablePrivateHost':error.code==400}
    except Exception as error:
        report['wordpressDotComSiteInfo']={'error':safe(str(error))}
    try:
        urllib.request.urlopen(site+'/index.php?rest_route=/jetpack/v4/connection',timeout=15)
        report['jetpackConnection']={'status':'present'}
    except urllib.error.HTTPError as error:
        report['jetpackConnection']={'status':error.code,'blockedWithoutPluginOrWpCom':error.code in (404,401,403)}
    except Exception as error:
        report['jetpackConnection']={'error':safe(str(error)),'blockedWithoutPluginOrWpCom':True}
    rpc=xmlrpc.client.ServerProxy(site+'/xmlrpc.php')
    blogs=rpc.wp.getUsersBlogs('MigrationAdmin',password)
    report['localXmlRpc']={'ok':True,'blogName':blogs[0]['blogName'],'xmlrpc':blogs[0]['xmlrpc']}
(out/'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes());assert receipt['passed'];artifact=receipt['artifacts'][0];apk=pathlib.Path(artifact['path']);assert hashlib.sha256(apk.read_bytes()).hexdigest()==artifact['sha256'];report['artifact']=artifact;(out/'build-receipt.json').write_text(json.dumps(receipt,indent=2))
import urllib.parse
if not a.launch_only:characterize_blocker()
with lock_path('ltb-android-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
    flock(lock,LOCK_EX)
    installed=False
    added_reverse=False
    try:
        if isolated_probe:
            assert 'package:'+package not in command('shell','pm','list','packages',package).splitlines(), 'Choose a device without an existing WordPress installation'
            if not a.launch_only and 'tcp:18767 tcp:18767' not in command('reverse','--list'):
                command('reverse','tcp:18767','tcp:18767')
                added_reverse=True
        else:
            command('reverse','tcp:18767','tcp:18767')
            try:command('uninstall',package)
            except Exception:pass
        report['install']=command('install',str(apk),timeout=180);assert 'Success' in report['install']
        installed=True
        start();tree=dump('launch');capture('launch')
        if a.launch_only:
            assert any(node.get('package')==package for node in tree.iter('node'))
            report['applicationId']=package
            report['variant']=receipt['variant']
            report['originalLaunchObserved']=True
            report['passed']=True
        elif a.probe and not a.self_hosted:
            tap('Enter your existing site address','self-hosted');tree=dump('site-address');capture('site-address')
            tap(package+':id/input','address','http://127.0.0.1:18767/blog/xmlrpc.php');tap(package+':id/bottom_button','discover');time.sleep(15);tree=dump('credentials');capture('credentials')
            pid=command('shell','pidof',package).strip().split()[0];logs=command('logcat','-d','--pid='+pid);report['discoveryLog']=[safe(line) for line in logs.splitlines() if re.search(r'NUX|Discovery|Invalid|invalid|XML.RPC|xmlrpc|Volley|Exception|site-info|Private',line)]
            report['observedControls']=[{k:n.get(k) for k in ['resource-id','text','content-desc']} for n in tree.iter('node') if n.get('text') or n.get('content-desc')]
            report['probeOnly']=True
        else:
            tree=dump('prologue')
            if found(tree,'Log in') and not found(tree,'Enter your existing site address'):
                tap('Log in','prologue-login')
            if found(dump('self-hosted-entry'),'Enter your existing site address'):
                tap('Enter your existing site address','self-hosted')
            else:
                # Some builds expose the site-address path via the overflow / "Enter your site address" label.
                tap(next(n.get('text') for n in dump('self-hosted-fallback').iter('node') if n.get('text') and 'site address' in n.get('text').lower()),'self-hosted')
            capture('site-address')
            # 127.0.0.1 (not localhost): LoginSiteAddressValidator rejects "localhost" as incomplete.
            site_url='http://127.0.0.1:18767/blog'
            report['siteUrlEntered']=site_url
            tap(package+':id/input','address',site_url)
            # Continue stays disabled until client-side URL validation passes.
            deadline=time.monotonic()+30
            while time.monotonic()<deadline:
                nodes=found(dump('discover-ready'),package+':id/bottom_button')
                if nodes and nodes[0].get('enabled')=='true':
                    break
                time.sleep(0.5)
            else:
                raise AssertionError('Continue stayed disabled after site URL entry (client URL validation)')
            tap(package+':id/bottom_button','discover')
            # Keep competing apps from stealing the window while site-info / private-host fallback runs.
            for other in ['io.element.android.x.debug','io.element.android.x','org.wikipedia.integration','org.wikipedia.alpha']:
                try:command('shell','am','force-stop',other)
                except Exception:pass
            # Patched login 1.6.0: site-info HTTP 400/isError for private hosts → handleSiteAddressError
            # → ShowPrivateSelfHostedLogin → Username. Do not fake WP.com success.
            try:
                wait('Username','credentials',timeout=120,keep_package=package)
            except AssertionError:
                tree=dump('after-discover-timeout');capture('after-discover-timeout')
                report['observedAfterDiscover']=[safe((n.get('text') or n.get('content-desc') or '')) for n in tree.iter('node') if n.get('text') or n.get('content-desc')]
                report['foregroundPackage']=next((n.get('package') for n in tree.iter('node') if n.get('package')),None)
                try:
                    pid=(command('shell','pidof',package).strip().split() or [''])[0]
                except Exception:
                    pid=''
                if pid:
                    try:
                        logs=command('logcat','-d','--pid='+pid)
                        report['discoveryLog']=[safe(line) for line in logs.splitlines() if re.search(r'site-info|400|XML.RPC|xmlrpc|Volley|Discovery|Private|SelfHosted|handleSiteAddress|INVALID_SITE',line)]
                    except Exception as log_error:
                        report['discoveryLogError']=safe(str(log_error))
                report['nativeSelfHostedPrivateDiscovery']=False
                report['privateHostLocalXmlRpcFallback']=False
                report['residualBlocker']={
                    'id':'wordpress-private-host-credentials-ui-not-reached',
                    'summary':'After Continue, Username/XML-RPC credentials UI did not appear within timeout.',
                    'doesNotFakeWordPressDotCom':True,
                }
                raise
            capture('credentials')
            pid=command('shell','pidof',package).strip().split()[0];logs=command('logcat','-d','--pid='+pid)
            report['discoveryLog']=[safe(line) for line in logs.splitlines() if re.search(r'site-info|400|XML.RPC|xmlrpc|Volley|Discovery|Private|SelfHosted',line)]
            report['wordpressDotComSiteInfoSeenInLog']=any('connect/site-info' in line and '400' in line for line in report['discoveryLog'])
            inputs=[n for n in dump('credential-fields').iter('node') if n.get('class')=='android.widget.EditText' and n.get('enabled')=='true']
            assert len(inputs)>=2,'Expected username and password fields after private-host fallback'
            def fill(node,text,name):
                x1,y1,x2,y2=map(int,re.findall(r'\d+',node.get('bounds')));command('shell','input','tap',str((x1+x2)//2),str((y1+y2)//2));time.sleep(.3)
                command('shell','input','keycombination','113','29');command('shell','input','keyevent','67');command('shell','input','text',text.replace(' ','%s'));time.sleep(.4)
                report['steps'].append({'name':name,'bounds':node.get('bounds'),'realUi':True,'input':True})
            fill(inputs[0],'MigrationAdmin','username');fill(inputs[1],password,'password')
            tap(package+':id/bottom_button','login-submit')
            # After XML-RPC auth, land on site/epilogue UI rather than the site-address error screen.
            deadline=time.monotonic()+120;landed=False
            while time.monotonic()<deadline:
                tree=dump('post-login');texts=' '.join((n.get('text') or '')+' '+(n.get('content-desc') or '') for n in tree.iter('node'))
                if any(token in texts for token in ['My Site','Continue','LTB Migration Site','Sites','GET STARTED','Log out','Switch Site']):
                    landed=True;break
                if 'couldn\'t be found' in texts.lower() or 'Check that the site URL entered is valid' in texts:
                    raise AssertionError('Fell back to site-address error UI')
                time.sleep(1.5)
            assert landed,'Self-hosted XML-RPC login did not reach a post-auth screen'
            capture('self-hosted-logged-in');report['nativeSelfHostedPrivateDiscovery']=True;report['privateHostLocalXmlRpcFallback']=True
            report['passed']=True
    except Exception as error:report['error']=safe(str(error));raise
    finally:
        try:
            if installed:
                command('shell','am','force-stop',package)
                if isolated_probe:report['uninstall']=command('uninstall',package).strip()
            if added_reverse:command('reverse','--remove','tcp:18767')
        except Exception as error:
            report['passed']=False
            report['cleanupError']=safe(str(error))
            raise
        finally:
            (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
