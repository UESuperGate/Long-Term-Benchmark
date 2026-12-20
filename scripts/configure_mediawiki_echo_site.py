"""Configure the real local Echo site's routing metadata without changing vendor code."""
import hashlib,json,pathlib,shutil
ROOT=pathlib.Path(__file__).resolve().parents[1]
settings=ROOT/'_sources/integration-services/mediawiki-1.43.13/LocalSettings.php'
backup=ROOT/'_sources/integration-services/private/mediawiki-before-echo-site.php'
out=ROOT/'audits/wikipedia_full_migration_20261210/local-echo-site-binding'
out.mkdir(exist_ok=False)
content=settings.read_text(encoding='utf8');marker='// Local Echo wiki routing metadata.'
assert marker not in content
shutil.copyfile(settings,backup)
addition='''
// Local Echo wiki routing metadata.
$wgConf->wikis = [ 'enwiki' ];
$wgConf->suffixes = [ 'wiki' ];
$wgConf->settings['wgServer']['enwiki'] = $wgServer;
$wgConf->settings['wgScriptPath']['enwiki'] = '/w';
$wgConf->settings['wgArticlePath']['enwiki'] = '/w/index.php?title=$1';
$wgConf->settings['wgSitename']['enwiki'] = 'Private Migration Wiki';
'''
settings.write_text(content+addition,encoding='utf8')
(out/'report.json').write_text(json.dumps({'agentResult':False,'vendorCodeUnchanged':True,'beforeSha256':hashlib.sha256(backup.read_bytes()).hexdigest(),'afterSha256':hashlib.sha256(settings.read_bytes()).hexdigest(),'configuration':addition,'reason':'Echo ForeignNotifications.getApiEndpoints reads wgConf, not the standalone global site settings.'},indent=2),encoding='utf8')
shutil.copyfile(__file__,out/'test-source.py')
print('Configured real local Echo routing; private settings and backup not displayed.')
