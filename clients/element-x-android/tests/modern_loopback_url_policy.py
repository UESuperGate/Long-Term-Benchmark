"""Compile the actual bridge URL predicates and exercise transport boundaries."""
from pathlib import Path
import argparse, hashlib, json, re, shutil, subprocess

ROOT = Path(__file__).resolve().parents[3]
p = argparse.ArgumentParser()
p.add_argument('--evidence', type=Path, required=True)
a = p.parse_args()
out = a.evidence.resolve()
out.mkdir(parents=True, exist_ok=False)
native = ROOT / 'clients/element-x-android/native'

def function(path, name):
    source = path.read_text(encoding='utf8')
    match = re.search(r'static bool ' + name + r'\(const std::string&url\)\{.*?\n\}', source, re.S)
    assert match, name
    return match.group()

origin = function(native / 'matrix_bridge_modern.cpp', 'permitted_homeserver')
authorization = function(native / 'matrix_oauth_modern.inc', 'permitted_oauth_authorization_url')
cases = [
    ('https://issuer.example/authorize?state=fixture', True),
    ('http://127.0.0.1:18787/oauth/authorize?state=fixture', True),
    ('http://127.0.0.1:1/a', True),
    ('http://127.0.0.1:65535/a', True),
    ('http://127.0.0.1:0/a', False),
    ('http://127.0.0.1:65536/a', False),
    ('http://127.0.0.1:/a', False),
    ('http://127.0.0.1:abc/a', False),
    ('http://127.0.0.1:18787', False),
    ('http://127.0.0.1:18787?state=fixture', False),
    ('http://127.0.0.1:18787/a#fragment', False),
    ('http://127.0.0.1:18787/a\n', False),
    ('http://user@127.0.0.1:18787/a', False),
    ('http://127.0.0.1:18787@evil.example/a', False),
    ('http://127.0.0.1.evil.example:18787/a', False),
    ('http://localhost:18787/a', False),
    ('http://10.0.2.2:18787/a', False),
    ('http://[::1]:18787/a', False),
    ('http://issuer.example/a', False),
    ('file:///authorize', False),
    ('https://issuer.example/a b', False),
]
program = '#include <string>\n#include <cassert>\n#include <cstdint>\n' + origin + '\n' + authorization + '\nint main(){\n'
for url, expected in cases:
    program += 'assert(permitted_oauth_authorization_url(' + json.dumps(url) + ')==' + str(expected).lower() + ');\n'
program += '}\n'
source = out / 'policy-test.cpp'
source.write_text(program, encoding='utf8')
compiler = shutil.which('g++')
assert compiler
subprocess.run([compiler, '-std=c++17', '-O0', '-static', str(source), '-o', str(out / 'policy-test.exe')], check=True)
subprocess.run([str(out / 'policy-test.exe')], check=True)
report = {'passed': True, 'kind': 'actual-production-oauth-url-policy', 'checks': len(cases),
          'productionFunctionsSha256': hashlib.sha256((origin + authorization).encode()).hexdigest(),
          'tlsVerificationDisabled': False, 'devicePass': False, 'nativeSdkSessionPass': False,
          'completeTaskPass': False}
(out / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf8')
print(json.dumps(report))
