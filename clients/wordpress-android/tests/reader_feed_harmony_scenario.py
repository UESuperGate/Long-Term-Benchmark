"""Declared full native feed workflow; all state transitions are external HTTP."""
import hashlib,json,re,time
from reader_harmony_scenario import ReaderScenarioCompleted

def run_reader_feed(report,service,tap,wait,start,command,dump,sign_in,verify,bundle,out,preload=False):
    # Harmony's sandbox path is read directly by the development device shell;
    # Android's run-as command is not the Harmony file-access mechanism.
    files='/data/app/el2/100/base/'+bundle+'/haps/entry/files/'
    def read_dom(filename,name,preloaded=False):
        deadline=time.monotonic()+30;last=None
        while time.monotonic()<deadline:
            try:
                raw=command('shell','cat',files+filename);(out/(name+'-raw.txt')).write_text(raw,encoding='utf8')
                value=json.loads(raw)
                if preloaded:
                    assert value['post']['siteId']=='701' and value['post']['postId']=='91';value=value['dom']
                for _ in range(3):
                    if isinstance(value,str):value=json.loads(value)
                assert value['title']=='Reader Post'
                assert 'Full Reader body from the service.' in value['text']
                assert any(row['complete'] and row['width']==1 and row['height']==1 for row in value['images'])
                assert value['firstParagraphColor']=='rgb(19, 47, 83)'
                (out/(name+'.json')).write_text(json.dumps(value,ensure_ascii=True,indent=2)+'\n',encoding='utf8');return value
            except (ValueError,KeyError,RuntimeError,AssertionError) as error:last=str(error)
            time.sleep(.4)
        (out/(name+'-failure.json')).write_text(json.dumps({'last':last},indent=2)+'\n',encoding='utf8')
        raise AssertionError('Actual preload/cold Web media DOM did not match: '+name)
    def sql_trace(name):
        deadline=time.monotonic()+15;last=None;raw=''
        while time.monotonic()<deadline:
            try:
                raw=command('shell','cat',files+'reader-feed-sql.json')
                (out/(name+'-raw.txt')).write_text(raw,encoding='utf8')
                value=json.loads(raw)
                if value.get('action')=='save' and any(row['stream']=='tag|5|bookmarked-posts' and row['siteId']=='701' and row['postId']=='91' and row['bookmarked'] is True for row in value['rows']):
                    (out/(name+'.json')).write_text(json.dumps(value,indent=2)+'\n',encoding='utf8')
                    assert all(re.fullmatch(r'\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z',row['dateTagged']) for row in value['rows'] if row['stream']=='tag|5|bookmarked-posts')
                    report['nativeSavedSqlReadBackPassed']=True;return
                last=value
            except (AssertionError,RuntimeError,ValueError) as error:last=str(error)
            time.sleep(.3)
        (out/(name+'-failure.json')).write_text(json.dumps({'last':last,'raw':raw,'path':files+'reader-feed-sql.json'},indent=2)+'\n',encoding='utf8')
        raise AssertionError('Committed native Reader SQL save read-back did not match the actual click')
    def choose(names,step):
        current=wait('reader-stream-title',step+'-current')['text']
        if current in names:return
        tap('reader-topics',step+'-open-topics')
        deadline=time.monotonic()+20
        while time.monotonic()<deadline:
            rows=dump(step+'-menu')
            row=next((item for item in rows if item.get('text') in names and item.get('visible')=='true' and item.get('enabled')!='false'),None)
            if row:
                bounds=list(map(int,re.findall(r'-?\d+',row['bounds'])));assert len(bounds)==4
                command('shell','uitest','uiInput','click',str((bounds[0]+bounds[2])//2),str((bounds[1]+bounds[3])//2))
                report['steps'].append({'name':step,'realUI':True,'visibleSourceResource':row['text']})
                wait('reader-stream-title',step+'-selected',row['text']);return
            time.sleep(.4)
        raise AssertionError('Could not select actual Reader topic: '+str(names))
    tap('guest-reader','open-real-guest-feed')
    wait('reader-post-701-91','guest-original-title','Feed & story 91')
    snapshot='/data/local/tmp/wp-feed-'+hashlib.sha256(str(out).encode()).hexdigest()[:16]+'.png'
    assert 'ABSENT' in command('shell','sh','-c','test ! -e '+snapshot+' && echo ABSENT'),'Preserve preexisting snapshot'
    try:
        # Official UITest CLI writes an explicit PNG in /data/local/tmp.
        # snapshot_display did not produce a file on this actual runtime.
        captured=command('shell','uitest','screenCap','-p',snapshot)
        (out/'guest-feed-screenshot-command.txt').write_text(captured,encoding='utf8')
        command('file','recv',snapshot,str(out/'guest-feed-source-labels.png'))
        assert command('shell','sha256sum',snapshot).split()[0]==hashlib.sha256((out/'guest-feed-source-labels.png').read_bytes()).hexdigest()
        report['guestFeedScreenshotCaptured']=True
    except (AssertionError,RuntimeError) as error:
        # Read-only supplementary evidence must not hide the product's SQL,
        # Unsave/Undo/cold and login assertions. A missing image proves nothing
        # about Chinese rendering; its own diagnostic status stays false.
        report['guestFeedScreenshotCaptured']=False
        report['guestFeedScreenshotError']=str(error)
    finally:
        command('shell','rm','-f',snapshot)
        report['temporaryFeedSnapshotRemoved']='ABSENT' in command('shell','sh','-c','test ! -e '+snapshot+' && echo ABSENT')
        assert report['temporaryFeedSnapshotRemoved']
    assert report['service']['readerFeedRequests'] and not any(row.get('authenticated') for row in report['service']['readerFeedRequests'])
    tap('reader-save-701-91','save-real-guest-post')
    sql_trace('actual-os-sql-save-readback')
    wait('reader-save-701-91','save-local-flag','Unsave')
    cached_asset_requests=None
    if preload:
        read_dom('reader-preload-1.json','actual-save-preload-web-dom',preloaded=True)
        requests=report['service'].get('readerAssetRequests',[])
        assert {'/reader-mobile.css','/reader-image.png','/reader-embed'}<={row['path'] for row in requests if row.get('status')==200}
        assert not any(row['kind']=='post' for row in report['service']['readerFeedRequests']),'Source preloader reads the existing post, not an invented post API'
        cached_asset_requests=len(requests);report['nativeSavedWebPreloadPassed']=True
    choose(('Saved','已保存'),'guest-saved-list')
    wait('reader-post-701-91','actual-local-bookmark-association')
    tap('reader-save-701-91','unsave-retains-real-undo-card')
    wait('reader-unsaved-91','actual-unsave-placeholder')
    tap('reader-undo-save-91','real-undo-save')
    wait('reader-post-701-91','undo-restores-card')
    if preload:service['setReaderAssetStatus'](503)
    start();wait('guest-reader','guest-cold-start');tap('guest-reader','cold-guest-feed')
    choose(('Saved','已保存'),'cold-saved-list');wait('reader-post-701-91','native-sql-cold-bookmark-survived')
    tap('reader-post-701-91','guest-real-full-article')
    wait('cloud-reader-title','guest-original-body-title','Feed & story 91')
    wait('cloud-reader-loaded','guest-worker-web-loaded','Article loaded')
    if preload:
        read_dom('reader-dom.json','actual-cold-prefetched-image-css')
        assert len(report['service'].get('readerAssetRequests',[]))==cached_asset_requests,'Cold Web retried an unavailable resource instead of reusing its real prefetched cache'
        report['nativeColdPrefetchedImageCssPassed']=True;service['setReaderAssetStatus'](200)
    wait('reader-sign-in','guest-action-requires-explicit-login')
    assert report['service']['issuedTokens']==0
    tap('reader-sign-in','actual-reader-login-route')
    sign_in('feed-auth');verify('feed-auth')
    tap('cloud-reader-feed-entry','authenticated-main-reader-route')
    wait('reader-post-701-91','authenticated-real-feed')
    wait('reader-save-701-91','guest-cache-does-not-leak-into-account','Save for later')
    choose(('Photography',),'real-rss-topic')
    tap('reader-post-0-959','real-rss-card-to-article')
    wait('cloud-reader-title','rss-source-full-body','An actual RSS feed post')
    wait('cloud-reader-loaded','rss-native-web-loaded','Article loaded')
    assert not any(row.get('id')=='cloud-reader-like' for row in dump('rss-source-no-like'))
    tap('cloud-reader-follow','real-rss-url-follow');wait('cloud-reader-follow','rss-follow-ack','Following')
    tap('cloud-reader-follow','real-rss-url-unfollow');wait('cloud-reader-follow','rss-unfollow-ack','Follow')
    tap('cloud-reader-back','rss-back-to-feed')
    choose(('Discover','发现'),'real-discover-topic')
    tap('reader-post-53424024-1010','discover-editor-pick-opens-original')
    wait('cloud-reader-title','actual-featured-post-title','Feed & story 111')
    wait('cloud-reader-loaded','featured-original-web-loaded','Article loaded')
    assert any(row['kind']=='post' and row['path'].endswith('/701/posts/111') for row in report['service']['readerFeedRequests'])
    tap('cloud-reader-back','featured-original-back')
    choose(('Following','关注中'),'back-to-following')
    service['setReaderFeed'](stage='gap')
    tap('reader-refresh','actual-request-newer-no-overlap')
    wait('reader-post-701-101','actual-newer-post')
    wait('reader-fill-gap','actual-source-second-last-gap')
    tap('reader-fill-gap','actual-before-gap-pagination')
    wait('reader-post-701-105','source-gap-fill-returned-post')
    assert not any(row.get('id')=='reader-post-701-91' for row in dump('old-before-gap-associations-deleted'))
    service['setReaderFeed'](stage='empty');tap('reader-refresh','actual-empty-response-retains-cache')
    wait('reader-post-701-101','empty-newer-keeps-real-cache')
    service['setReaderFeed'](stage='gap',failures=[503]);tap('reader-refresh','real-independent-feed-503')
    wait('reader-error','feed-network-error-visible');wait('reader-post-701-101','503-keeps-existing-post')
    service['setReaderFeed'](failures=[503]);issued=report['service']['issuedTokens']
    start();wait('cloud-sites-title','actual-auth-cold-recovery');tap('cloud-reader-feed-entry','cold-main-feed')
    wait('reader-error','cold-live-refresh-fails');wait('reader-post-701-101','actual-native-relational-feed-cache-survives')
    assert report['service']['issuedTokens']==issued
    command('shell','uitest','uiInput','keyEvent','2')
    wait('cloud-account-entry','back-main-to-login-shell');tap('cloud-account-entry','real-account-after-reader')
    wait('cloud-sites-title','authenticated-account-still-owned');tap('cloud-sign-out','explicit-reader-account-sign-out')
    wait('cloud-login-title','reader-account-signed-out')
    cleanup_raw=command('shell','cat',files+'reader-cache-cleanup.json')
    (out/'actual-os-sql-logout-row-count-raw.txt').write_text(cleanup_raw,encoding='utf8')
    cleanup=json.loads(cleanup_raw)
    (out/'actual-os-sql-logout-row-count.json').write_text(json.dumps(cleanup,indent=2)+'\n',encoding='utf8');assert cleanup['readerRows']==0
    report['nativeSqlLogoutClearPassed']=True
    start();wait('guest-reader','cold-after-logout')
    tap('guest-reader','guest-after-logout');choose(('Saved','已保存'),'guest-no-private-saved-state')
    wait('reader-empty','logout-cleared-real-native-reader-store')
    report['nativeReaderFeedPassed']=True
    report['nativeGuestReaderPassed']=True
    report['nativeSavedUndoColdPassed']=True
    report['nativeRssReaderPassed']=True
    report['nativeDiscoverOriginalPassed']=True
    report['nativeFeedGapColdPassed']=True
    report['wholeReaderDomainAccepted']=False
    report['originalAndroidFeedUiCompared']=False
    raise ReaderScenarioCompleted()
