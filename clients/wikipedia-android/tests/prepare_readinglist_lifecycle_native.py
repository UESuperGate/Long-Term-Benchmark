"""Bind prepared external-fault/native-UI drivers to already frozen HAPs."""
import argparse
import ast
import hashlib
import json
from pathlib import Path
import shutil

ROOT=Path(__file__).resolve().parents[3]


def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser=argparse.ArgumentParser();parser.add_argument('--evidence',type=Path,required=True);args=parser.parse_args()
    out=args.evidence.resolve();assert out.is_relative_to(ROOT/'audits');out.mkdir(exist_ok=False)
    sources=[]
    for name in ['harmony_readinglist_cold_ui.py','prepare_account_readinglist_fixture.py','task04_gateway_host.py',
                 'task04_service_gateway.py','task04_readinglist_accounts.py','task04_hdc_mapping.py']:
        source=Path(__file__).with_name(name);ast.parse(source.read_text(encoding='utf8'))
        shutil.copy2(source,out/name);sources.append({'path':source.relative_to(ROOT).as_posix(),'sha256':sha(source)})
    subjects=[]
    for role,build in [('independent-cold','readinglists-project-origin-build-20261217-v2'),('logout-lifecycle','readinglists-project-origin-build-20261217-v4')]:
        directory=ROOT/'audits/wikipedia_full_migration_20261210'/build
        build_report=json.loads((directory/'report.json').read_text(encoding='utf8'));freeze=json.loads((directory/'frozen/freeze.json').read_text(encoding='utf8'))
        assert build_report['passed'] and freeze['passed'] and freeze['compiledSourceReceiptVerified']
        assert sha(directory/'frozen/subject.hap')==freeze['hapSha256']
        if role=='logout-lifecycle':
            source_freeze=json.loads((directory/'frozen/source-freeze.json').read_text(encoding='utf8'))
            assert 'confirmed logout and signed-out account eligibility' in source_freeze['contains']
        subjects.append({'role':role,'project':freeze['project'],'bundle':freeze['bundle'],'hapSha256':freeze['hapSha256'],
                         'frozenArtifact':str((directory/'frozen/subject.hap').relative_to(ROOT)),'freezeReportSha256':sha(directory/'frozen/freeze.json')})
    preflight=ROOT/'audits/wikipedia_full_migration_20261210/readinglist-cold-fixture-preflight-20261217-v3/report.json'
    host=json.loads(preflight.read_text(encoding='utf8'));assert host['passed'] and host['actualPermanentAndAnonymousUserinfoObserved'] and host['gatewayCleanup']['passed']
    report={'passed':True,'preparationOnly':True,'applicationInstalled':False,'deviceLockTaken':False,'sdkLockTaken':False,
            'nativeClientPassed':False,'canonicalCaseVerdict':False,'historicalAcceptanceChanged':False,'sources':sources,'subjects':subjects,
            'hostPreflight':{'path':preflight.relative_to(ROOT).as_posix(),'sha256':sha(preflight),'actualAuthenticatedFixture':True,'actualAnonymousAndPermanentObserver':True},
            'plannedAssertions':['External account fixture via real cookie/CSRF, then actual client sync; no client store injection.',
                                 'Old PID absence, exact new PID ownership and fresh cold Saved All rows while external ReadingLists returns 503.',
                                 'Optional new-origin5 round: real logout cancel leaves account/member state unchanged.',
                                 'Optional new-origin5 round: real confirmed logout API failure, four real seconds without ReadingLists RPC, fresh cold signed-out Saved UI.',
                                 'Actual upstream anonymous userinfo after restoring API, then real UI login and actual ReadingLists recovery.',
                                 'Every ended/failed/interrupted round cleans its own new bundle, full package absence, mapping, UI file, HAP, child process and listener.'],
            'limits':['No actual lifecycle Native has run in this preparation.',
                      'The independent external-device fixture is not a repeat of the earlier UI-created identity chain.',
                      'Local secure-store write failure and all-account/temporary-account matrices are not covered by the planned happy-storage native round.']}
    shutil.copy2(__file__,out/Path(__file__).name);(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps({'passed':True,'preparationOnly':True,'subjects':len(subjects),'sources':len(sources),'nativeClientPassed':False}))


if __name__=='__main__':main()
