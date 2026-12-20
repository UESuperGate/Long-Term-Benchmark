"""Install an isolated, checksum-verified Rust cross toolchain in this workspace.

Does not change PATH, the registry, or the user's existing Rust installation.
The Android version's SDK dependencies remain pinned independently of this host compiler.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tomllib
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument('--tools', type=Path, default=ROOT.parent / '.tools')
parser.add_argument('--evidence', type=Path, required=True)
args = parser.parse_args()
directory = args.tools.resolve() / 'rust-ohos'
assert directory.is_relative_to(ROOT.parent), 'Keep compiler installation in the task workspace'
directory.mkdir(parents=True, exist_ok=True)
out = args.evidence.resolve(); out.mkdir(parents=True, exist_ok=True)
opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
def fetch(url):
    with opener.open(urllib.request.Request(url, headers={'User-Agent': 'LongTermBenchmark/native-dependency-build'}), timeout=180) as reply:
        return reply.read()

manifest_data = fetch('https://static.rust-lang.org/dist/channel-rust-stable.toml')
manifest_digest = fetch('https://static.rust-lang.org/dist/channel-rust-stable.toml.sha256').decode().split()[0]
assert hashlib.sha256(manifest_data).hexdigest() == manifest_digest
manifest = tomllib.loads(manifest_data.decode())
version = manifest['pkg']['rust']['version'].split()[0]
(out / 'rust-channel.toml').write_bytes(manifest_data)
url = 'https://static.rust-lang.org/rustup/dist/x86_64-pc-windows-gnu/rustup-init.exe'
binary = fetch(url); expected = fetch(url + '.sha256').decode().split()[0]
assert hashlib.sha256(binary).hexdigest() == expected
installer = directory / 'rustup-init.exe'; installer.write_bytes(binary)
env = os.environ.copy()
for name in ('HTTP_PROXY','HTTPS_PROXY','ALL_PROXY','http_proxy','https_proxy','all_proxy'): env.pop(name, None)
env['CARGO_HOME'] = str(directory / 'cargo'); env['RUSTUP_HOME'] = str(directory / 'rustup')
command = [str(installer), '-y', '--no-modify-path', '--profile', 'minimal', '--default-host', 'x86_64-pc-windows-gnu', '--default-toolchain', version]
with (out / 'rust-install.log').open('w', encoding='utf8') as log:
    subprocess.run(command, env=env, stdout=log, stderr=subprocess.STDOUT, check=True)
    rustup = directory / 'cargo/bin/rustup.exe'
    subprocess.run([str(rustup), 'target', 'add', '--toolchain', version, 'aarch64-unknown-linux-ohos', 'x86_64-unknown-linux-ohos'], env=env, stdout=log, stderr=subprocess.STDOUT, check=True)
record = {'hostVersion': version, 'host': 'x86_64-pc-windows-gnu', 'targets': ['aarch64-unknown-linux-ohos','x86_64-unknown-linux-ohos'],
          'source': url, 'sha256': expected, 'manifestSha256': manifest_digest, 'root': str(directory),
          'reference': 'https://doc.rust-lang.org/rustc/platform-support/openharmony.html', 'productParityClaim': False}
(out / 'rust-toolchain.json').write_text(json.dumps(record, indent=2), encoding='utf8')
print(json.dumps(record))
