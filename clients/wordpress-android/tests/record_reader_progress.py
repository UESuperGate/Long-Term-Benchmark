"""Record bounded evidence without changing any unit status or formal acceptance."""
from pathlib import Path
import hashlib
import json

ROOT=Path(__file__).resolve().parents[3]
AUDIT=ROOT/'audits/wordpress_parallel_20261216'


def reference(folder, **extra):
    path=AUDIT/folder/'report.json'
    row=json.loads(path.read_text(encoding='utf-8'))
    return {'report':path.relative_to(ROOT).as_posix(),'reportSha256':hashlib.sha256(path.read_bytes()).hexdigest(),
            'passed':row['passed'],**extra}


def main():
    ledger=json.loads((AUDIT/'cloud-native-role-ledger-v11.json').read_text(encoding='utf-8'))
    ledger['productionRcpTransport']=reference('native-http-rcp-product-native-v2',cases=29,
        productTransportPassed=True,fullCookieParityPassed=False,fullProductUiPassed=False,
        uninstalled=True,absenceVerified=True,
        boundary='Actual first-dispatch production transport; exact redirect statuses/methods/cookies/stream/size cancellation. Not whole Cloud/Reader UI.')
    ledger['readerProductionPreparation']={
        'bodyCodegen':reference('reader-body-original-ui-codegen-v5',nativeHarmonyPassed=False),
        'protocol':reference('reader-full-production-protocol-v2',nativeClientPassed=False),
        'fullReaderUiPassed':False,'formalVanillaFirstReleasePassed':False,
        'boundary':'Production Latest-to-Reader route, original parser worker, native Web/images and OS relational comments/post cache implemented. SDK/type/UI validation remains separate; no status promotion.'}
    ledger['componentReferences'].append(reference('cookie-reader-extended-native-v6',platform='android',
        cookieQueries=36,readerTitles=295,readerExcerpts=295,privateImagePredicates=44,
        fullProductUiPassed=False,uninstalled=True,absenceVerified=True))
    destination=AUDIT/'cloud-native-role-ledger-v12.json'
    assert not destination.exists()
    destination.write_text(json.dumps(ledger,indent=2)+'\n',encoding='utf-8')
    progress=ROOT/'clients/wordpress-android/provenance/unit-progress.json'
    data=json.loads(progress.read_text(encoding='utf-8'))
    statuses={key:row.get('status') for key,row in data['units'].items()}
    for name in ('WordPress/reader','WordPress/ui/reader'):
        row=data['units'][name]
        row['note']+=' Production Reader page now connects Latest navigation, complete original parser worker/body, Web media and OS relational post/comment caches. Actual Android295 titles+excerpts and44 media rules anchor source helpers; real TCP14-step Reader protocol passes. Full native Harmony Reader UI, private-media TLS and formal Vanilla/four-role acceptance remain pending.'
        for path in ('reader-full-production-protocol-v2','reader-body-original-ui-codegen-v5','cookie-reader-extended-native-v6'):
            item=f'audits/wordpress_parallel_20261216/{path}/report.json'
            if item not in row['evidence']:row['evidence'].append(item)
    for name in ('WordPress/networking','libs/networking/networking'):
        row=data['units'][name]
        row['note']+=' First dispatch now uses real RCP autoRedirect=false;29-case native production transport round verifies source redirects without replaying POST. Full CookieJar parity remains open.'
        row['evidence'].append('audits/wordpress_parallel_20261216/native-http-rcp-product-native-v2/report.json')
    assert statuses=={key:row.get('status') for key,row in data['units'].items()}
    progress.write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print(json.dumps({'ledger':destination.relative_to(ROOT).as_posix(),'unitStatusesUnchanged':True}))


if __name__=='__main__':main()
