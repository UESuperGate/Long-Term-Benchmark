"""Compare the production attachment converter with frozen upstream Backup.proto."""
from pathlib import Path
import argparse, base64, hashlib, json, subprocess

ROOT = Path(__file__).resolve().parents[3]
p = argparse.ArgumentParser()
p.add_argument('--evidence',type=Path,required=True)
p.add_argument('--protoc',type=Path,default=ROOT.parent/'.tools/protoc-29.3/bin/protoc.exe')
a = p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
commits={'base':'d0b314d2d7197c38737c6189d1f6c294e76e247e','final':'d8d36376f480eb4669efe8bfee94b2c196a9f7bd'}
report={'passed':False,'agentResult':False,'kind':'frozen-backup-proto-converter-reference',
        'androidDeviceRegression':False,'fullBackupContainer':False,'roles':{}}
try:
    for role,commit in commits.items():
        directory=out/role;directory.mkdir()
        sources={}
        for relative in ['lib/archive/src/main/protowire/Backup.proto',
                         'app/src/main/java/org/thoughtcrime/securesms/backup/v2/util/ArchiveConverterExtensions.kt']:
            data=subprocess.check_output(['git','--no-lazy-fetch','-C',str(ROOT/'_sources/full_client_inventory/signal-android.git'),
                                          'show',commit+':'+relative])
            (directory/Path(relative).name).write_bytes(data)
            sources[relative]=hashlib.sha256(data).hexdigest()
        proto=(directory/'Backup.proto').read_text(encoding='utf8')
        if role=='final':assert 'optional bytes audioWaveform = 14;' in proto and 'optional float audioDurationSeconds = 15;' in proto
        else:assert 'audioWaveform' not in proto
        pointer={'remoteId':'cdn-audio','cdn':2,'contentType':'audio/aac','name':'voice.aac','size':19,
                 'key':base64.b64encode(bytes([33])*64).decode(),'digest':base64.b64encode(bytes([55])*32).decode()}
        if role=='final':pointer.update(audioWaveform=[0,85,170,255],audioDurationSeconds=8.5)
        text='''contentType: "audio/aac"
fileName: "voice.aac"
locatorInfo {
 key: "KEY"
 size: 19
 transitCdnKey: "cdn-audio"
 transitCdnNumber: 2
 encryptedDigest: "DIGEST"
}
'''.replace('KEY','\\041'*64).replace('DIGEST','\\067'*32)
        if role=='final':text+='audioWaveform: "\\000\\125\\252\\377"\naudioDurationSeconds: 8.5\n'
        encoded=subprocess.run([str(a.protoc),'--proto_path='+str(directory),'--encode=signal.backup.FilePointer','Backup.proto'],
                               input=text.encode(),capture_output=True,check=True).stdout
        (directory/'pointer.binproto').write_bytes(encoded)
        result=subprocess.run(['node',str(ROOT/'clients/signal-android/tests/attachment_backup_codec.cjs')],
                              input=json.dumps({'pointer':pointer,'portable':role=='final','referenceHex':encoded.hex()}).encode(),
                              capture_output=True,check=True)
        actual=json.loads(result.stdout)
        assert actual['encodedHex']==encoded.hex(),(role,'Wire encoding differs from frozen proto')
        assert actual['restored']==pointer,(role,'Restored pointer differs from frozen proto')
        report['roles'][role]={'androidCommit':commit,'sources':sources,'protobufBytes':len(encoded),
                               'protobufSha256':hashlib.sha256(encoded).hexdigest(),'exportMatches':True,'restoreMatches':True}
    report['protocVersion']=subprocess.check_output([str(a.protoc),'--version'],text=True).strip()
    report['passed']=True
finally:
    (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps(report))
