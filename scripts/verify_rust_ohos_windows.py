"""Compile and run a real Rust standard-library probe on OpenHarmony.

This is toolchain/ABI evidence only, never a Matrix/Signal/WordPress product claim.
"""
from __future__ import annotations
import argparse, hashlib, json, os, subprocess, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin
parser = argparse.ArgumentParser(); parser.add_argument('--evidence', type=Path, required=True); parser.add_argument('--serial', default='127.0.0.1:10178'); args = parser.parse_args()
out = args.evidence.resolve(); out.mkdir(parents=True, exist_ok=True)
toolroot = ROOT.parent / '.tools/rust-ohos'
env = os.environ.copy(); env['RUSTUP_HOME'] = str(toolroot / 'rustup'); env['CARGO_HOME'] = str(toolroot / 'cargo')
rustc = toolroot / 'cargo/bin/rustc.exe'
sdk = Path('C:/Program Files/Huawei/DevEco Studio/sdk/default/openharmony/native')
source = out / 'probe.rs'
source.write_text('''use std::{fs, sync::{Arc, Mutex}, thread};
fn main() {
 let path = std::env::args().nth(1).expect("test file path");
 let value = Arc::new(Mutex::new(0)); let mut workers = vec![];
 for _ in 0..4 { let value = value.clone(); workers.push(thread::spawn(move || { for _ in 0..1000 { *value.lock().unwrap() += 1; } })); }
 for worker in workers { worker.join().unwrap(); }
 assert_eq!(*value.lock().unwrap(), 4000);
 fs::write(&path, "OpenHarmony Rust persistence\\n").unwrap();
 assert_eq!(fs::read_to_string(&path).unwrap(), "OpenHarmony Rust persistence\\n");
 fs::remove_file(&path).unwrap();
 println!("rust-abi-probe: PASS arch={} os={} threads=4 increments=4000 storage=verified", std::env::consts::ARCH, std::env::consts::OS);
}''', encoding='utf8')
report = {'passed': False, 'kind': 'native-rust-toolchain-abi', 'productParityClaim': False, 'builds': []}
def run(values, **kwargs):
    result = subprocess.run([str(v) for v in values], env=env, capture_output=True, text=True, encoding='utf8', errors='replace', timeout=180, **kwargs)
    if result.returncode: raise RuntimeError(result.stdout + result.stderr)
    return result.stdout + result.stderr
try:
    report['compiler'] = run([rustc, '--version', '--verbose'])
    for arch in ('x86_64', 'aarch64'):
        target = arch + '-unknown-linux-ohos'; binary = out / ('probe-' + arch)
        command = [rustc, '--edition=2021', source, '--target', target, '-o', binary, '-C', 'linker=' + str(sdk / 'llvm/bin/clang.exe'), '-C', 'link-arg=--target=' + arch + '-linux-ohos', '-C', 'link-arg=--sysroot=' + str(sdk / 'sysroot'), '-C', 'link-arg=-fuse-ld=lld']
        log = run(command); (out / (arch + '-build.log')).write_text(log, encoding='utf8')
        report['builds'].append({'target': target, 'sha256': hashlib.sha256(binary.read_bytes()).hexdigest(), 'bytes': binary.stat().st_size})
    hdc = str(hdc_bin())
    def device(*values): return run([hdc, '-t', args.serial, *values])
    with lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock, LOCK_EX)
        architecture = device('shell', 'uname', '-m').strip(); report['deviceArchitecture'] = architecture
        assert architecture in ('x86_64','aarch64'), architecture
        remote = '/data/local/tmp/ltb-rust-abi-probe'
        try:
            device('file', 'send', str(out / ('probe-' + architecture)), remote)
            device('shell', 'chmod', '700', remote)
            output = device('shell', remote, remote + '.data'); report['execution'] = output
            assert 'rust-abi-probe: PASS' in output, output
            report['passed'] = True
        finally:
            device('shell', 'rm', '-f', remote, remote + '.data')
except Exception as error:
    report['error'] = str(error); raise
finally:
    (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
print(json.dumps(report))
