"""Verify real release FFI backup keys against frozen upstream known vectors."""
from pathlib import Path
import argparse, hashlib, json, shlex, shutil, subprocess, sys

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--build-report', type=Path, required=True)
    p.add_argument('--evidence', type=Path, required=True)
    p.add_argument('--prepare-only', action='store_true')
    p.add_argument('--serial', default='127.0.0.1:15555')
    a = p.parse_args()
    out = a.evidence.resolve(); out.mkdir(parents=True, exist_ok=False)
    report = dict(passed=False, agentResult=False, fullClientParity=False, installedApp=False)
    try:
        build = json.loads(a.build_report.read_text(encoding='utf8'))
        assert build['passed'] and build['target'] == 'x86_64-unknown-linux-ohos'
        names = {'v0.69.1': 'libsignal-v0691', 'v0.102.2': 'libsignal-v01022', 'v0.103.0': 'libsignal-v01030'}
        source = ROOT / '_sources' / names[build['sourceTag']]
        assert subprocess.check_output(['git', '-C', str(source), 'rev-parse', build['sourceTag']+'^{commit}'], text=True).strip() == build['sourceCommit']
        library = Path(build['artifact']['path'])
        assert hashlib.sha256(library.read_bytes()).hexdigest() == build['artifact']['sha256']
        header = source / 'swift/Sources/SignalFfi/signal_ffi.h'
        shutil.copy2(header, out / 'signal_ffi.h')
        for name in ['rust/message-backup/src/key.rs', 'rust/account-keys/src/backup.rs']:
            target = out / 'upstream' / name; target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source / name, target)
        modern = build['sourceTag'] != 'v0.69.1'
        code = r'''
#include "signal_ffi.h"
#include <dlfcn.h>
#include <stdio.h>
#include <string.h>
#include <stdint.h>
#define CHECK(test) do { if (!(test)) { fprintf(stderr,"backup-keys: FAIL line %d\n",__LINE__); return 1; } } while(0)
#define LOAD(name) __typeof__(&name) f_##name = (__typeof__(&name))dlsym(library,#name); CHECK(f_##name)
#define OK(expr) do { SignalFfiError *error=(expr); if(error) { f_signal_error_free(error); CHECK(0); } } while(0)
static void hex(const char *text, uint8_t *bytes) {
  for(size_t i=0;i<strlen(text)/2;i++){unsigned value;sscanf(text+2*i,"%2x",&value);bytes[i]=(uint8_t)value;}
}
int main(int argc,char **argv) {
  CHECK(argc==2); void *library=dlopen(argv[1],RTLD_NOW|RTLD_LOCAL); CHECK(library);
  LOAD(signal_error_free); LOAD(signal_backup_key_derive_backup_id);
  LOAD(signal_message_backup_key_from_backup_key_and_backup_id); LOAD(signal_message_backup_key_destroy);
  LOAD(signal_message_backup_key_get_aes_key); LOAD(signal_message_backup_key_get_hmac_key);
  uint8_t key[32],aci[17]={0},id[16],expected_id[16],aes[32],hmac[32],expected_aes[32],expected_hmac[32];
  hex("ea26a2ddb5dba5ef9e34e1b8dea1f5ae7f255306a6d2d883e542306eaa9fe985",key);
  hex("659aa5f4a28dfcc11ea1b997537a3d95",aci+1);
  hex("8a624fbc45379043f39f1391cddc5fe8",expected_id);
  OK(f_signal_backup_key_derive_backup_id(&id,&key,&aci)); CHECK(memcmp(id,expected_id,16)==0);
  SignalMutPointerMessageBackupKey handle={0};
#ifdef MODERN
  OK(f_signal_message_backup_key_from_backup_key_and_backup_id(&handle,&key,&id,NULL));
#else
  OK(f_signal_message_backup_key_from_backup_key_and_backup_id(&handle,&key,&id));
#endif
  OK(f_signal_message_backup_key_get_aes_key(&aes,(SignalConstPointerMessageBackupKey){handle.raw}));
  OK(f_signal_message_backup_key_get_hmac_key(&hmac,(SignalConstPointerMessageBackupKey){handle.raw}));
  hex("e143f4ad5668d8bfed2f88562f0693f53bda2c0e55c9d71730f30e24695fd6df",expected_aes);
  hex("f425e22a607c529717e1e1b29f9fe139f9d1c7e7d01e371c7753c544a3026649",expected_hmac);
  CHECK(memcmp(aes,expected_aes,32)==0 && memcmp(hmac,expected_hmac,32)==0);
  OK(f_signal_message_backup_key_destroy(handle));
#ifdef MODERN
  uint8_t token[32];hex("69207061737320746865206b6e69666520746f207468652061786f6c6f746c21",token);
  OK(f_signal_message_backup_key_from_backup_key_and_backup_id(&handle,&key,&id,&token));
  OK(f_signal_message_backup_key_get_aes_key(&aes,(SignalConstPointerMessageBackupKey){handle.raw}));
  OK(f_signal_message_backup_key_get_hmac_key(&hmac,(SignalConstPointerMessageBackupKey){handle.raw}));
  hex("602af6ecfc09d695a8d58da9f18225e967979c5e03543ca0224a03cca3d9735e",expected_aes);
  hex("20e6ab57b87e051f3e695e953cf8a261dd307e4f92ae2921673f1d397e07887b",expected_hmac);
  CHECK(memcmp(aes,expected_aes,32)==0 && memcmp(hmac,expected_hmac,32)==0);
  OK(f_signal_message_backup_key_destroy(handle));
  token[0]^=1;
  OK(f_signal_message_backup_key_from_backup_key_and_backup_id(&handle,&key,&id,&token));
  OK(f_signal_message_backup_key_get_aes_key(&aes,(SignalConstPointerMessageBackupKey){handle.raw}));
  CHECK(memcmp(aes,expected_aes,32)!=0);OK(f_signal_message_backup_key_destroy(handle));
#endif
  aci[1]^=1;OK(f_signal_backup_key_derive_backup_id(&id,&key,&aci)); CHECK(memcmp(id,expected_id,16)!=0);
  aci[0]=1;SignalFfiError *invalid=f_signal_backup_key_derive_backup_id(&id,&key,&aci);
  CHECK(invalid);f_signal_error_free(invalid);
  dlclose(library);puts("backup-keys: PASS upstream vectors, account isolation, PNI rejection, release secrecy mode");return 0;
}
'''
        native = out / 'backup-keys.c'; native.write_text(code, encoding='utf8')
        binary = out / 'backup-keys'
        sdk = Path('D:/Envs/Huawei/Sdk/default/openharmony/native')
        command = [sdk/'llvm/bin/clang.exe', '--target=x86_64-linux-ohos', '--sysroot='+str(sdk/'sysroot'),
                   native, '-ldl', '-o', binary]
        if modern: command.insert(1, '-DMODERN=1')
        compiled = subprocess.run([str(v) for v in command], capture_output=True, text=True, encoding='utf8', errors='replace')
        (out/'compile.log').write_text(compiled.stdout+compiled.stderr, encoding='utf8')
        assert compiled.returncode == 0, 'Native backup key probe compilation failed'
        report.update(sourceTag=build['sourceTag'], sourceCommit=build['sourceCommit'],
                      librarySha256=build['artifact']['sha256'], probeSha256=hashlib.sha256(binary.read_bytes()).hexdigest(),
                      compiled=True, forwardSecrecyVector=modern)
        if a.prepare_only:
            report['preparedOnly'] = True
        else:
            def device(*values):
                args = [hdc_bin(), '-t', a.serial]
                args.extend(['shell', ' '.join(shlex.quote(str(v)) for v in values[1:])] if values[0]=='shell' else values)
                result = subprocess.run(args, capture_output=True, text=True, encoding='utf8', errors='replace', timeout=180)
                assert result.returncode == 0, 'Device command failed'
                return result.stdout + result.stderr
            remote = '/data/local/tmp/ltb-backup-keys-'+hashlib.sha256(str(out).encode()).hexdigest()[:16]
            with lock_path('ltb-arkts-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lease:
                flock(lease, LOCK_EX)
                assert device('shell','uname','-m').strip()=='x86_64'
                assert device('shell','sh','-c',f'test ! -e {remote} && test ! -e {remote}.so && echo unused').strip()=='unused'
                try:
                    device('file','send',str(library),remote+'.so');device('file','send',str(binary),remote)
                    device('shell','chmod','700',remote)
                    output=device('shell',remote,remote+'.so');(out/'execution.txt').write_text(output,encoding='utf8')
                    assert 'backup-keys: PASS' in output, 'Native vector verification failed'
                    report['passed']=True
                finally:
                    device('shell','rm','-f',remote,remote+'.so')
                    report['remoteArtifactsAbsent']=device('shell','sh','-c',f'test ! -e {remote} && test ! -e {remote}.so && echo absent').strip()=='absent'
                    assert report['remoteArtifactsAbsent'], 'Owned native artifacts were not removed'
    except Exception as error:
        report['passed']=False;report['error']=str(error)
    (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps(report));return 0 if report.get('passed') or report.get('preparedOnly') else 1


if __name__ == '__main__':
    raise SystemExit(main())
