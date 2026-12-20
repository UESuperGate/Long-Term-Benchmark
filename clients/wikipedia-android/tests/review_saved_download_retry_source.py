"""Pin both original task04 download chains; source evidence, not device execution."""
import hashlib
import json
from pathlib import Path
import shutil

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / 'audits/wikipedia_full_migration_20261210/saved-download-retry-source-review-20261217-v2'
SOURCES = [
    'savedpages/SavedPageSyncService.kt',
    'savedpages/SavedPageSyncNotification.kt',
    'dataclient/okhttp/UnsuccessfulResponseInterceptor.kt',
    'dataclient/okhttp/OfflineCacheInterceptor.kt',
    'dataclient/okhttp/OkHttpConnectionFactory.kt',
    'dataclient/okhttp/HttpStatusException.kt',
    'util/ThrowableUtil.kt',
    'connectivity/ConnectionStateMonitor.kt',
    'readinglist/db/ReadingListPageDao.kt',
    'readinglist/sync/ReadingListSyncAdapter.kt',
    'readinglist/ReadingListBehaviorsUtil.kt',
]


def main():
    OUT.mkdir(parents=True, exist_ok=False)
    report = {'scope': 'source_review_only', 'deviceExecuted': False,
              'cryptoOrAppCodeExecuted': False, 'roles': {},
              'requirements': {
                  'fixed90SecondAutomaticRetry': 'not present in the pinned original download worker',
                  'resourceCompleteness': 'retain strict migration completeness; never count missing resources ready',
                  'networkBoundary': 'controlled local 429 remains a real exercised failure, not a public-network skip',
                  'original429Status': 'source-derived known tolerance: HTTP 429 can mark page saved without complete resource graph',
                  'automaticReenqueueLimit': 'enqueue alone does not select STATUS_SAVED rows; an actual offline intent transition plus forcedSave can requeue them',
                  'forcedSaveGuard': 'DAO only changes status when offline differs or forcedSave is false; repeating offline=true/forcedSave=true on an already offline page does not requeue it',
                  'pendingNative': ['controlled 429 resource integrity and explicit user requeue',
                                    'actual network transition for transient pending rows',
                                    'actual DAO user mutation and sync-finally enqueue opportunity'],
              }}
    for role, folder in [('base', 'wikipedia-android-task04-base-20261216-v3'),
                         ('final', 'wikipedia-android-task04-final-20261216-v5')]:
        project = ROOT / '_sources' / folder
        src = project / 'app/src/main/java/org/wikipedia'
        texts = {}
        files = []
        for rel in SOURCES:
            path = src / rel
            data = path.read_bytes()
            text = data.decode('utf-8-sig').replace('\r\n', '\n')
            texts[rel] = text
            dest = OUT / role / 'source' / rel
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(data)
            files.append({'path': str(path.relative_to(ROOT)),
                          'sha256': hashlib.sha256(data).hexdigest(),
                          'lines': len(text.splitlines())})
        svc = texts[SOURCES[0]]
        assertions = {
            'oneTimeWork': 'OneTimeWorkRequestBuilder<SavedPageSyncService>()' in svc,
            'initialDelay2Seconds': 'ENQUEUE_DELAY = 2L' in svc and '.setInitialDelay(ENQUEUE_DELAY, TimeUnit.SECONDS)' in svc,
            'replaceConnectedWork': 'ExistingWorkPolicy.REPLACE' in svc and 'NetworkType.CONNECTED' in svc,
            'noResultRetryOrRetryAfter': all(x not in svc for x in ['Result.retry(', 'Retry-After', '90_000', '90000']),
            'pageQueueFiltersStatuses': 'getAllPagesToBeForcedSave()' in svc and 'getAllPagesToBeSaved()' in svc,
            'nonTransientExceptionMarksSaved': 'if (!ThrowableUtil.isOffline(e) && !ThrowableUtil.isTimeout(e) && !ThrowableUtil.isNetworkError(e))' in svc and 'page.status = ReadingListPage.STATUS_SAVED' in svc,
            'onlySuccessfulResponsesCached': 'response.isSuccessful && response.networkResponse != null' in texts[SOURCES[3]],
            'httpExceptionIsIOException': 'class HttpStatusException : IOException' in texts[SOURCES[5]],
            'networkPredicateNotHttpStatus': 'throwableContainsException(e, SSLException::class.java)' in texts[SOURCES[6]],
            'onlineTransitionEnqueues': 'if (online != prevOnline)' in texts[SOURCES[7]] and 'SavedPageSyncService.enqueue()' in texts[SOURCES[7]],
            'forcedOfflineCanRequeueSaved': 'it.status = ReadingListPage.STATUS_QUEUE_FOR_FORCED_SAVE' in texts[SOURCES[8]],
            'forcedSaveRequiresOfflineTransition': 'if (it.offline != offline || !forcedSave)' in texts[SOURCES[8]],
            'actualUserToggleFlipsOffline': '.markPagesForOffline(listOf(page), !page.offline, forcedSave)' in texts[SOURCES[10]],
            'syncFinallyEnqueuesAfterProgressClear': texts[SOURCES[9]].index('IN_PROGRESS = false\n                SavedPageSyncService.enqueue()') > 0,
            'notificationResumeEnqueues': 'instance.setSyncPaused(false)\n                SavedPageSyncService.enqueue()' in texts[SOURCES[1]],
        }
        test_inventory = []
        for tree in ['test', 'androidTest']:
            for test in sorted((project / 'app/src' / tree).rglob('*.kt')):
                data = test.read_bytes()
                body = data.decode('utf-8-sig')
                if any(term in body for term in ['SavedPageSyncService', 'OfflineCacheInterceptor', 'verifyArticleHasDownloaded', 'verifyArticleHasNotDownloaded']):
                    test_inventory.append({'path': str(test.relative_to(ROOT)),
                                           'sha256': hashlib.sha256(data).hexdigest(),
                                           'testNames': [line.strip() for line in body.splitlines() if 'fun ' in line],
                                           'contains429OrRetryAfter': '429' in body or 'Retry-After' in body})
                    dest = OUT / role / 'tests' / test.relative_to(project / 'app/src')
                    dest.parent.mkdir(parents=True, exist_ok=True)
                    dest.write_bytes(data)
        report['roles'][role] = {'sourceFiles': files, 'sourceAssertions': assertions,
                                 'relevantTestInventory': test_inventory,
                                 'sourceAssertionsPassed': all(assertions.values())}
    report['passed'] = all(v['sourceAssertionsPassed'] for v in report['roles'].values())
    shutil.copy2(__file__, OUT / Path(__file__).name)
    (OUT / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf-8')
    print(json.dumps({'passed': report['passed'], 'scope': report['scope'],
                      'roles': {k: v['sourceAssertions'] for k, v in report['roles'].items()}}))
    return 0 if report['passed'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
