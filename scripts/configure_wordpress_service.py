"""Install a real private WordPress site and capture mail locally, without SMTP."""
import argparse,json,os,pathlib,secrets,subprocess
ROOT=pathlib.Path(__file__).resolve().parents[1];services=ROOT/'_sources/integration-services';private=services/'private';site=services/'wordpress-7.2'
p=argparse.ArgumentParser();p.add_argument('--evidence',type=pathlib.Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
assert not (site/'wp-config.php').exists();dbpassword=secrets.token_hex(32);adminpassword=secrets.token_hex(32)
(private/'wordpress-admin-password.txt').write_text(adminpassword);(private/'wordpress-db-password.txt').write_text(dbpassword)
report={'installed':False,'agentResult':False,'site':'http://127.0.0.1:18767/blog','version':'7.2','emailDelivery':'local-capture-only','username':'MigrationAdmin'}
php=ROOT.parent/'.tools/php-8.3.37';env=dict(os.environ);env['PATH']=str(php)+os.pathsep+env['PATH']
try:
 sql="CREATE DATABASE ltb_wordpress CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci; CREATE USER 'ltb_wordpress'@'127.0.0.1' IDENTIFIED BY '"+dbpassword+"'; GRANT ALL ON ltb_wordpress.* TO 'ltb_wordpress'@'127.0.0.1';"
 r=subprocess.run([str(ROOT.parent/'.tools/mariadb-11.8.10/bin/mariadb.exe'),'--defaults-file='+str(private/'mariadb-root-client.ini')],input=sql,capture_output=True,text=True,encoding='utf8',timeout=30)
 (out/'database.log').write_text((r.stdout+r.stderr).replace(dbpassword,'[redacted]'));assert r.returncode==0,'Database setup failed'
 lines=['<?php',"define('DB_NAME','ltb_wordpress');","define('DB_USER','ltb_wordpress');","define('DB_PASSWORD','"+dbpassword+"');","define('DB_HOST','127.0.0.1:18766');","define('DB_CHARSET','utf8mb4');","define('DB_COLLATE','');","$table_prefix='wp_';","define('WP_HOME','http://127.0.0.1:18767/blog');","define('WP_SITEURL','http://127.0.0.1:18767/blog');","define('WP_ENVIRONMENT_TYPE','local');","define('DISABLE_WP_CRON',true);","define('AUTOMATIC_UPDATER_DISABLED',true);","define('WP_AUTO_UPDATE_CORE',false);"]
 for key in ['AUTH_KEY','SECURE_AUTH_KEY','LOGGED_IN_KEY','NONCE_KEY','AUTH_SALT','SECURE_AUTH_SALT','LOGGED_IN_SALT','NONCE_SALT']:lines.append("define('"+key+"','"+secrets.token_hex(48)+"');")
 lines += ["if(!defined('ABSPATH'))define('ABSPATH',__DIR__.'/');","require_once ABSPATH.'wp-settings.php';"]
 (site/'wp-config.php').write_text('\n'.join(lines)+'\n')
 mu=site/'wp-content/mu-plugins';mu.mkdir(exist_ok=True)
 # Private capture is outside the served root; no messages leave this machine.
 mailpath=str(private/'wordpress-mail.jsonl').replace('\\','/')
 (mu/'ltb-private-mail.php').write_text("<?php\nadd_filter('pre_wp_mail',function($return,$atts){file_put_contents('"+mailpath+"',json_encode($atts).PHP_EOL,FILE_APPEND|LOCK_EX);return true;},10,2);\n")
 script=private/'install-wordpress.php';passwordpath=str(private/'wordpress-admin-password.txt').replace('\\','/');sitepath=str(site).replace('\\','/')
 script.write_text("<?php\ndefine('WP_INSTALLING',true);$_SERVER['HTTP_HOST']='127.0.0.1:18767';$_SERVER['REQUEST_URI']='/blog/';require '"+sitepath+"/wp-load.php';require '"+sitepath+"/wp-admin/includes/upgrade.php';$r=wp_install('LTB Migration Site','MigrationAdmin','admin@example.invalid',false,'',trim(file_get_contents('"+passwordpath+"')),'en_US');if(is_wp_error($r)){fwrite(STDERR,$r->get_error_message());exit(1);}update_option('blog_public',0);echo json_encode(['installed'=>true,'userId'=>$r['user_id'],'site'=>get_option('siteurl')]);\n")
 r=subprocess.run([str(php/'php.exe'),'-c',str(php/'php.ini'),str(script)],capture_output=True,text=True,encoding='utf8',errors='replace',env=env,timeout=120)
 (out/'install.log').write_text((r.stdout+r.stderr).replace(adminpassword,'[redacted]').replace(dbpassword,'[redacted]'));assert r.returncode==0,'WordPress installation failed'
 report['result']=json.loads(r.stdout);report['installed']=True
finally:(out/'report.json').write_text(json.dumps(report,indent=2))
