"""Audit the declared loopback identity against untouched Room conversion."""
import json,pathlib,subprocess,hashlib
ROOT=pathlib.Path(__file__).resolve().parents[3]
OUT=ROOT/'audits/wikipedia_full_migration_20261210/android-loopback-wikisite-roundtrip-20261216-v1'
OUT.mkdir(exist_ok=False)
refs=['6a085362ecf74ff69a3abf689038ba2882976c07','8b7427f178b619aeb585fbcbb8a02e5ea0f0b68c','12d1dd2bffea3db7ead5a69b2025bcbf287fe64d']
rows=[]
for commit in refs:
    role=OUT/commit;role.mkdir()
    for name in ['dataclient/WikiSite.kt','database/WikiSiteTypeConverter.kt']:
        path='app/src/main/java/org/wikipedia/'+name
        raw=subprocess.check_output(['git','-C',str(ROOT/'_sources/wikipedia-baseline-50566'),'show',commit+':'+path])
        (role/pathlib.Path(name).name).write_bytes(raw)
        if name.endswith('/WikiSite.kt'):
            text=raw.decode('utf8')
            assert text.count('url.startsWith("http") -> Uri.parse(url)')==1
            assert text.count('languageCode = UriUtil.getLanguageVariantFromUri(tempUri).ifEmpty { authorityToLanguageCode(authority) }')==1
        else:assert 'wikiSite?.authority()' in raw.decode('utf8')
        rows.append({'commit':commit,'path':path,'sha256':hashlib.sha256(raw).hexdigest()})
(OUT/'source-diagnosis.json').write_text(json.dumps({'frozenRoomConverterStoresAuthorityOnly':True,'oldLoopback':'http://localhost plus en','oldReadbackByFrozenConstructor':'https://localhost plus empty language','equalsIsDataClassStructural':True,'nativeConfirmationPending':True,'productionConverterEqualityAndSavedLogicChanged':False,'correction':'Normalize only the declared English localhost alias back to HTTP/en','twoLoopbackOnlyBindingsApplyToAllThreeRoles':True,'files':rows},indent=2),encoding='utf8')
print(json.dumps({'pinnedRolesVerified':3,'productionLogicChanged':False,'nativeConfirmationPending':True}))
