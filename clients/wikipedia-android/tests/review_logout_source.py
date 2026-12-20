"""Pin source-level logout/login rules independently of native acceptance."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil

ROOT=Path(__file__).resolve().parents[3]


def main():
    parser=argparse.ArgumentParser();parser.add_argument('--evidence',type=Path,required=True)
    args=parser.parse_args();out=args.evidence.resolve();assert out.is_relative_to(ROOT/'audits');out.mkdir(exist_ok=False)
    projects={'base':'wikipedia-android-task04-base-20261216-v3','final':'wikipedia-android-task04-final-20261216-v5'}
    checks={
        'settings/LogoutPreference.kt':['.setNegativeButton(R.string.logout_dialog_cancel_button_text)',
            'WikipediaApp.instance.logOut()','Prefs.readingListsLastSyncTime = null','Prefs.isReadingListSyncEnabled = false'],
        'WikipediaApp.kt':['}.invokeOnCompletion {','resetAfterLogOut()','AccountUtil.removeAccount()',
            'SharedPreferenceCookieManager.instance.clearAllCookies()','notificationDao().deleteAll()'],
        'login/LoginActivity.kt':['Prefs.isReadingListSyncEnabled = true','Prefs.readingListPagesDeletedIds = emptySet()',
            'Prefs.readingListsDeletedIds = emptySet()','ReadingListSyncAdapter.manualSyncWithForce()'],
        'readinglist/sync/ReadingListSyncAdapter.kt':['!AccountUtil.isLoggedIn','Prefs.isReadingListsRemoteDeletePending','return@withContext Result.success()']}
    manifest=[]
    for role,project in projects.items():
        for name,fragments in checks.items():
            source=ROOT/'_sources'/project/'app/src/main/java/org/wikipedia'/name;text=source.read_text(encoding='utf8')
            assert all(fragment in text for fragment in fragments),(role,name)
            target=out/role/name;target.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(source,target)
            manifest.append({'role':role,'path':source.relative_to(ROOT).as_posix(),'sha256':hashlib.sha256(source.read_bytes()).hexdigest(),'confirmedFragments':fragments})
    source_root=ROOT/'clients/wikipedia-android/harmony/entry/src/main/ets'
    for name in ['core/Library.ts','core/WikiModel.ts','core/ReadingSyncDemand.ts','core/MediaWiki.ts','app/Runtime.ets','pages/Index.ets']:
        source=source_root/name;target=out/'canonical'/name;target.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(source,target)
        manifest.append({'role':'canonical','path':source.relative_to(ROOT).as_posix(),'sha256':hashlib.sha256(source.read_bytes()).hexdigest()})
    report={'passed':True,'sourceReviewOnly':True,'nativeClientPassed':False,'applicationInstalled':False,
            'canonicalCaseVerdict':False,'historicalAcceptanceChanged':False,'sources':manifest,
            'findings':['Both frozen roles require explicit logout confirmation, clear the sync timestamp and disable local sync.',
                        'Local account/cookies/notifications are reset from remote logout completion, including failure.',
                        'Adapter skips a signed-out account before token or ReadingLists REST, including remote-delete pending.',
                        'Login enables a server check, clears both deletion ID preferences and dispatches manual force sync.',
                        'New signedOut eligibility retains local members and the separate remote-delete intent; it does not synthesize credentials.'],
            'pending':['ArkTS/HAP compilation','actual logout confirmation/cancellation native UI','secure-store failure native evidence','dual-platform logout/relogin round'],
            'frozenOriginV4AndAgentV8Modified':False}
    shutil.copy2(__file__,out/Path(__file__).name);(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps({'passed':True,'frozenSourceFiles':len(projects)*len(checks),'nativeClientPassed':False}))


if __name__=='__main__':main()
