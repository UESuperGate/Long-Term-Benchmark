"""Record frozen source versus legacy acceptance-adapter differences; never rescore history."""
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]


def main():
    out=ROOT/'audits/wikipedia_full_migration_20261210/task04-contract-source-review-20261216-v1'
    out.mkdir(parents=True,exist_ok=False)
    paths=[
        'benchmark_projects/wikipedia-android/migrations/04_reading_lists/canonical/transitions.json',
        'benchmark_projects/wikipedia-android/migrations/04_reading_lists/android/final/src/action/kotlin/org/wikipedia/readinglist/SavedActionPrefix.kt',
        'benchmark_projects/wikipedia-android/migrations/04_reading_lists/android/native/final/app/src/main/upstream/kotlin/org/wikipedia/readinglist/SavedActionPrefix.kt',
        'audits/wikipedia_full_migration_20261210/task04-source-contract-20261216-v1/final/app/src/main/java/org/wikipedia/readinglist/ReadingListsFragment.kt',
        'audits/wikipedia_full_migration_20261210/task04-source-contract-20261216-v1/final/app/src/main/java/org/wikipedia/readinglist/ReadingListsViewModel.kt']
    sources=[{'path':p,'sha256':hashlib.sha256((ROOT/p).read_bytes()).hexdigest()} for p in paths]
    adapter=(ROOT/paths[1]).read_text(encoding='utf8')
    for name in ['enterSavedSearchQuery','retryPullToRefreshAndCompleteSync']:
        start=adapter.index('    fun '+name)
        end=adapter.find('\n    fun ',start+1)
        if end<0:end=adapter.find('\n    private fun ',start+1)
        (out/(name+'.kt.txt')).write_text(adapter[start:end],encoding='utf8')
    review={
        'kind':'source-contract-review-only','sources':sources,
        'historicalAcceptanceChanged':False,'taskBindingsChanged':False,'agentResultStarted':False,
        'fullClientParity':False,'nativeCasePassed':False,
        'findings':[
            {'caseId':'rl_search_before_debounce_returns_empty',
             'legacyAdapter':'Constructs an empty JSONArray whenever elapsedMillis < 150, then directly writes rows and searchQuery.',
             'frozenSource':'debounce retains the previous emitted uiState; initial state has empty rows before first emission. Cold and warm subscriptions require distinct observations.',
             'action':'Do not clear warm production rows to reproduce adapter output. Capture actual subscription lifecycle.'},
            {'caseId':'rl_sync_retry_from_collections_switches_to_all_articles',
             'legacyAdapter':'Writes ALL_ARTICLES and a fixed Synced_Article row into intermediate/final JSON; records production method names as strings.',
             'frozenSource':'onRefresh sets refreshing, prompts for ineligible accounts, otherwise enables sync and calls manualSyncWithForce. Neither this handler nor the ViewModel resets selectedTab to ALL_ARTICLES.',
             'action':'Preserve production current tab; separately record any real fragment recreation that initializes the default tab.'}],
        'limits':['The legacy adapter may remain usable for its frozen historical calibration; it is not evidence that these state changes came from the complete pinned product.',
                  'This review does not automatically change any canonical expectation or historical score. Exact shared-client case observations remain pending.']}
    (out/'report.json').write_text(json.dumps(review,indent=2),encoding='utf8')
    print(out)


if __name__=='__main__':
    main()
