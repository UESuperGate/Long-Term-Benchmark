"""Pin the original Saved display-title contract; never alter case expectations."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil

ROOT=Path(__file__).resolve().parents[3]


def main():
    parser=argparse.ArgumentParser();parser.add_argument('--evidence',type=Path,required=True);parser.add_argument('--include-legacy',action='store_true')
    args=parser.parse_args();out=args.evidence.resolve();assert out.is_relative_to(ROOT/'audits');out.mkdir(exist_ok=False)
    upstream=ROOT/'_sources/wikipedia-android-task04-final-20261216-v5/app/src/main/java/org/wikipedia'
    checks={
        'readinglist/database/ReadingListPage.kt':['StringUtils.stripAccents(StringUtil.fromHtml(displayTitle).toString())'],
        'readinglist/ReadingListsViewModel.kt':['title = displayTitle','page.accentInvariantTitle.contains(titleFilter','lhs.accentInvariantTitle.compareTo(rhs.accentInvariantTitle'],
        'readinglist/SaveArticleSheetViewModel.kt':['title = title.displayText','getInfoByPageIdsOrTitles(null, title.prefixedText)','it.displayTitle(title.wikiSite.languageCode)'],
        'dataclient/Service.kt':['inprop=varianttitles|displaytitle','suspend fun getInfoByPageIdsOrTitles'],
        'dataclient/mwapi/MwQueryPage.kt':['return varianttitles?.get(langCode).orEmpty().ifEmpty { title }']}
    manifest=[]
    for name,fragments in checks.items():
        source=upstream/name;text=source.read_text(encoding='utf8');assert all(fragment in text for fragment in fragments),name
        target=out/'original'/name;target.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(source,target)
        manifest.append({'path':source.relative_to(ROOT).as_posix(),'sha256':hashlib.sha256(source.read_bytes()).hexdigest(),'confirmedFragments':fragments})
    if args.include_legacy:
        legacy_checks={
            'readinglist/database/ReadingList.kt':['lhs.accentInvariantTitle.compareTo(rhs.accentInvariantTitle, true)','SORT_BY_RECENT_ASC -> list.pages.sortWith','lhs.mtime.compareTo(rhs.mtime)'],
            'readinglist/database/ReadingListPage.kt':['StringUtils.stripAccents(StringUtil.fromHtml(displayTitle).toString())'],
            'readinglist/ReadingListBehaviorsUtil.kt':['val normalizedQuery = StringUtils.stripAccents(searchQuery)','page.accentInvariantTitle.contains(normalizedQuery, true)','it.lang == page.lang && it.apiTitle == page.apiTitle'],
            'readinglist/ReadingListFragment.kt':['ReadingListBehaviorsUtil.searchListsAndPages(lifecycleScope, query)','setSearchQuery(s.trim())']}
        for role,project in [('base','wikipedia-android-task04-base-20261216-v3'),('final','wikipedia-android-task04-final-20261216-v5')]:
            for name,fragments in legacy_checks.items():
                source=ROOT/'_sources'/project/'app/src/main/java/org/wikipedia'/name;text=source.read_text(encoding='utf8');assert all(fragment in text for fragment in fragments),(role,name)
                target=out/'legacy-original'/role/name;target.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(source,target)
                manifest.append({'role':role,'path':source.relative_to(ROOT).as_posix(),'sha256':hashlib.sha256(source.read_bytes()).hexdigest(),'confirmedFragments':fragments})
    for name in ['WikiModel.ts','MediaWiki.ts','SaveArticleSheet.ts','SavedCollections.ts']:
        source=ROOT/'clients/wikipedia-android/harmony/entry/src/main/ets/core'/name
        target=out/'canonical'/name;target.parent.mkdir(exist_ok=True);shutil.copy2(source,target)
        manifest.append({'path':source.relative_to(ROOT).as_posix(),'sha256':hashlib.sha256(source.read_bytes()).hexdigest()})
    if args.include_legacy:
        for name in ['core/Library.ts','pages/Index.ets']:
            source=ROOT/'clients/wikipedia-android/harmony/entry/src/main/ets'/name;target=out/'canonical'/name;target.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(source,target)
            manifest.append({'path':source.relative_to(ROOT).as_posix(),'sha256':hashlib.sha256(source.read_bytes()).hexdigest()})
    report={'passed':True,'sourceReviewOnly':True,'nativeClientPassed':False,'applicationInstalled':False,
            'canonicalCaseVerdict':False,'historicalAcceptanceChanged':False,'sources':manifest,
            'findings':['Display labels and search/name-sort inputs use displayTitle; composite identity uses language and API title.',
                        'The original redirect metadata request includes varianttitles|displaytitle; MwQueryPage chooses the current-language variant then the API title.',
                        'The patched Saved UI uses plain display labels; its control IDs and navigation retain API titles.',
                        'The existing htmlText utility covers common markup/entities; this review does not prove all Android fromHtml entity or whitespace cases.'],
            'frozenOriginV4AndAgentV8Modified':False,'newHapAndNativeValidationPending':True}
    if args.include_legacy:
        report['findings']+=['Both original roles search globally from a named list and trim in onQueryChange; those behaviours remain unchanged.',
                             'Legacy page sort modes 2/3 retain their original oldest/recent directions; only name-sort/search display inputs changed.',
                             'This subsequent legacy fix is canonical source only. The already built origin5 HAP is also unchanged.']
        report['legacyBranchesIncluded']=True;report['frozenOriginV5Modified']=False
    shutil.copy2(__file__,out/Path(__file__).name);(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps({'passed':True,'originalSources':len(checks),'newHapAndNativeValidationPending':True}))


if __name__=='__main__':main()
