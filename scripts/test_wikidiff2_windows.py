"""Execute the upstream JSON golden tests through the actual Windows PHP adapter."""
import argparse,hashlib,json,pathlib,re,subprocess
ROOT=pathlib.Path(__file__).resolve().parents[1]
parser=argparse.ArgumentParser();parser.add_argument('--evidence',type=pathlib.Path,required=True);args=parser.parse_args();out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
report={'passed':False,'agentResult':False,'upstreamTests':[],'coreSourceModified':False}
for file in sorted((ROOT/'_sources/wikidiff2-1.14.1/tests').glob('*.phpt')):
    text=file.read_text(encoding='utf8')
    if 'wikidiff2_inline_json_diff(' not in text:continue
    source=text.split('--FILE--\n',1)[1].split('--EXPECT--\n',1)[0]
    expected=text.split('--EXPECT--\n',1)[1].strip()
    target=out/(file.stem+'.php');target.write_text(source,encoding='utf8',newline='\n')
    result=subprocess.run([str(ROOT.parent/'.tools/php-8.3.37/php.exe'),'-d','auto_prepend_file='+str(ROOT/'ports/wikidiff2-windows/bootstrap.php'),str(target)],capture_output=True,timeout=60)
    actual=result.stdout.decode('utf8').replace('\r\n','\n').strip();(out/(file.stem+'.actual.txt')).write_text(actual,encoding='utf8')
    passed=result.returncode==0 and actual==expected
    report['upstreamTests'].append({'file':file.name,'sha256':hashlib.sha256(file.read_bytes()).hexdigest(),'passed':passed,'exitCode':result.returncode,'stderr':result.stderr.decode('utf8','replace')[:500]})
report['passed']=bool(report['upstreamTests']) and all(item['passed'] for item in report['upstreamTests'])
(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps(report))
assert report['passed']
