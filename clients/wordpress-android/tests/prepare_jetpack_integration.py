"""Build input for testing one later-version feature in a disposable project."""
import argparse
import hashlib
import json
import re
from pathlib import Path
import shutil

ROOT = Path(__file__).resolve().parents[3]
PROFILE = 'entry/src/main/ets/core/ProductProfile.ts'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--feature', choices=('jetpack', 'account-domains', 'account-domains-base', 'cloud-account', 'cloud-account-base'), default='jetpack')
    parser.add_argument('--reader',action='store_true',help='Explicit controlled Reader CSS and read-only DOM observation profile')
    parser.add_argument('--reader-media-origin',default='')
    parser.add_argument('--reader-media-proxy',default='')
    parser.add_argument('--reader-media-ca',type=Path)
    parser.add_argument('--bundle', help='Assign an independent installation for a device regression')
    args = parser.parse_args()
    target = args.output.resolve()
    source = ROOT / 'clients/wordpress-android/harmony'
    if not target.is_relative_to(ROOT / '_sources') or target == ROOT / '_sources' or target.exists():
        parser.error('Use a new project path under _sources')
    original = (source / PROFILE).read_bytes()
    is_cloud = args.feature in ('cloud-account', 'cloud-account-base')
    if is_cloud:
        old = b"export const CLOUD_API_ORIGIN: string = 'https://public-api.wordpress.com';"
        new = b"export const CLOUD_API_ORIGIN: string = 'http://127.0.0.1:18788';"
        scope = 'WordPress 23.7 shared cloud authentication and statistics against the stateful controlled service'
    elif args.feature == 'jetpack':
        old = b'export const JETPACK_REST_CONNECTION: boolean = false;'
        new = old.replace(b'false', b'true')
        scope = 'Jetpack connection read feature from 26.8 onward'
    else:
        old = b"export const ACCOUNT_DOMAIN_DIRECTORY_ROUTE: string = '';"
        new = old.replace(b"''", b"'/ltb-wpcom/v1/all-domains'")
        scope = 'WordPress 23.7 account domain list using the authenticated controlled service'
    if original.count(old) != 1:
        raise ValueError('Canonical WordPress profile must keep the optional entry disabled')
    enabled = original.replace(old, new)
    credential_input = b'export const TEST_APPLICATION_PASSWORD_INPUT: boolean = false;'
    assert enabled.count(credential_input) == 1
    if not is_cloud:
        enabled = enabled.replace(credential_input, credential_input.replace(b'false', b'true'))
    else:
        replacements = {
            b"export const CLOUD_CLIENT_ID: string = '';": b"export const CLOUD_CLIENT_ID: string = 'public-fixture-client';",
            b"export const CLOUD_CLIENT_SECRET: string = '';": b"export const CLOUD_CLIENT_SECRET: string = 'public-fixture-secret';",
            b"export const CLOUD_LOGIN_ENDPOINT: string = 'https://wordpress.com/wp-login.php?action=login-endpoint';": b"export const CLOUD_LOGIN_ENDPOINT: string = 'http://127.0.0.1:18788/wp-login.php?action=login-endpoint';",
            b"export const CLOUD_TOKEN_ENDPOINT: string = 'https://public-api.wordpress.com/oauth2/token';": b"export const CLOUD_TOKEN_ENDPOINT: string = 'http://127.0.0.1:18788/oauth2/token';",
        }
        for before, after in replacements.items():
            assert enabled.count(before) == 1
            enabled = enabled.replace(before, after)
        if args.feature == 'cloud-account-base':
            before = b"export const CLOUD_AUTH_PROTOCOL: 'fluxc-2.53.0'|'fluxc-2.55.1' = 'fluxc-2.55.1';"
            assert enabled.count(before) == 1
            enabled = enabled.replace(before, before.replace(b"= 'fluxc-2.55.1'", b"= 'fluxc-2.53.0'"))
            before=b"export const READER_SOURCE_VERSION:'23.6'|'23.7'='23.7';"
            assert enabled.count(before)==1
            enabled=enabled.replace(before,before.replace(b"='23.7'",b"='23.6'"))
            scope = 'WordPress23.6 explicit FluxC2.53 legacy password/OTP protocol; remaining UI branches require separate validation'
    if args.reader:
        if not is_cloud:parser.error('--reader requires cloud-account/cloud-account-base')
        changes={
            b"export const READER_CSS_BASE_URL:string='https://wordpress.com/calypso/reader-mobile.css';":b"export const READER_CSS_BASE_URL:string='http://127.0.0.1:18788/reader-mobile.css';",
            b"export const TEST_READER_DOM_TRACE:boolean=false;":b"export const TEST_READER_DOM_TRACE:boolean=true;",
        }
        for before,after in changes.items():
            assert enabled.count(before)==1
            enabled=enabled.replace(before,after)
        scope+='; actual Reader post/OS relational cache/Web/worker and comment pipeline with external CSS fixture/read-only DOM evidence'
    if args.reader_media_origin or args.reader_media_proxy or args.reader_media_ca:
        if not args.reader or not all((args.reader_media_origin,args.reader_media_proxy,args.reader_media_ca)):
            parser.error('Private media requires --reader and all three explicit media network inputs')
        from urllib.parse import urlsplit
        origin=urlsplit(args.reader_media_origin);proxy=urlsplit(args.reader_media_proxy)
        if origin.scheme!='https' or origin.hostname is None or origin.username or origin.password or origin.path not in ('','/') or origin.query or origin.fragment:
            parser.error('Use an exact HTTPS logical media origin')
        if proxy.scheme!='http' or proxy.hostname!='127.0.0.1' or not proxy.port or proxy.path or proxy.query or proxy.fragment or proxy.username or proxy.password:
            parser.error('Use an explicit loopback CONNECT proxy port')
        pem=args.reader_media_ca.read_text(encoding='ascii')
        if not pem.startswith('-----BEGIN CERTIFICATE-----') or '-----END CERTIFICATE-----' not in pem or 'PRIVATE KEY' in pem:
            parser.error('Provide public CA certificates only')
        for name,value in [('ORIGIN',args.reader_media_origin.rstrip('/')),('PROXY',args.reader_media_proxy),('CA_PEM',pem)]:
            before=("export const TEST_READER_MEDIA_"+name+":string='';").encode()
            after=("export const TEST_READER_MEDIA_"+name+":string="+json.dumps(value)+";").encode()
            assert enabled.count(before)==1;enabled=enabled.replace(before,after)
        scope+='; exact-origin per-RCP-session CONNECT proxy and CA, no system trust/DNS changes'
    if args.feature == 'account-domains-base':
        legacy = b'export const LEGACY_ACCOUNT_DOMAIN_DIRECTORY: boolean = false;'
        assert enabled.count(legacy) == 1
        enabled = enabled.replace(legacy, legacy.replace(b'false', b'true'))
        scope = 'WordPress 23.6 Jetpack account domain directory before purchase navigation'
    if args.bundle and not re.fullmatch(r'org\.wordpress\.harmony\.integration\.[a-z][a-z0-9]*', args.bundle):
        parser.error('Use an independent WordPress integration bundle name')
    shutil.copytree(source, target, ignore=shutil.ignore_patterns('build', '.hvigor', '.benchmark-build-receipt.json'))
    if args.reader:
        config_path=target/'hvigor/hvigor-config.json5'
        config=json.loads(config_path.read_text(encoding='utf-8'))
        config['nodeOptions']={'maxOldSpaceSize':768,'maxSemiSpaceSize':16}
        config['execution']={'parallel':False,'daemon':False}
        config_path.write_text(json.dumps(config,indent=2)+'\n',encoding='utf-8')
    (target / PROFILE).write_bytes(enabled)
    if args.bundle:
        app = target / 'AppScope/app.json5'
        app.write_text(re.sub(r'(?<="bundleName":\s)"[^"]+"', '"'+args.bundle+'"', app.read_text(encoding='utf8'), count=1), encoding='utf8')
        assert json.loads(app.read_text(encoding='utf8'))['app']['bundleName'] == args.bundle
    if args.reader:
        labels=target/'AppScope/resources/base/element/string.json'
        values=json.loads(labels.read_text(encoding='utf-8'))
        for row in values['string']:
            if row['name']=='app_name':row['value']='WordPress Reader reference'
        labels.write_text(json.dumps(values,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
        app_file=target/'AppScope/app.json5';app=json.loads(app_file.read_text(encoding='utf-8'))
        app['app']['versionName']='23.6' if args.feature=='cloud-account-base' else '23.7'
        app['app']['versionCode']=236000 if args.feature=='cloud-account-base' else 237000
        app_file.write_text(json.dumps(app,indent=2)+'\n',encoding='utf-8')
    record = {'scope': scope, 'formalSnapshot': False,
              'testApplicationPasswordInput': not is_cloud, 'controlledReader':args.reader,
              'changedFile': PROFILE, 'canonicalSha256': hashlib.sha256(original).hexdigest(),
              'integrationSha256': hashlib.sha256(enabled).hexdigest()}
    if args.reader_media_ca:
        record['controlledReaderMediaNetwork']={'origin':args.reader_media_origin.rstrip('/'),'proxy':args.reader_media_proxy,
            'publicCaSha256':hashlib.sha256(pem.encode('ascii')).hexdigest(),'systemTrustChanged':False,'deviceDnsChanged':False,
            'boundary':'Exact-origin RCP session inputs only; unrelated/default requests retain system trust. No private key packaged.'}
    binding = 'account-domains' if args.feature == 'account-domains-base' else args.feature
    (target / (binding+'-profile-binding.json')).write_text(json.dumps(record, indent=2)+'\n', encoding='utf8')
    print(json.dumps(record))


if __name__ == '__main__':
    main()
