"""Import version-pinned language metadata; never use a moving upstream checkout."""
from pathlib import Path
import hashlib
import json
import subprocess
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / '_sources/wikipedia-baseline-50566'
EXPECTED = '6a085362ecf74ff69a3abf689038ba2882976c07'
if subprocess.check_output(['git', '-C', str(SOURCE), 'rev-parse', 'HEAD'], text=True).strip() != EXPECTED:
    raise RuntimeError('Unexpected upstream commit')
relative = 'app/src/main/res/values/languages_list.xml'
raw = (SOURCE / relative).read_bytes()
arrays = {node.attrib['name']: [item.text or '' for item in node] for node in ET.fromstring(raw)}
codes = arrays['preference_language_keys']
names = arrays['preference_language_canonical_names']
variants = {}
for entry in arrays['preference_language_variants']:
    parent, values = entry.split('|')
    for variant in values.split(','): variants[variant] = parent
target = ROOT / 'clients/wikipedia-android/harmony/entry/src/main/ets/core/LanguageData.ts'
text = '// Generated from Wikipedia Android ' + EXPECTED + '; Apache-2.0.\n'
text += 'export const languageCodes: string[] = ' + json.dumps(codes, ensure_ascii=False) + ';\n'
text += 'export const languageNames: string[] = ' + json.dumps(names, ensure_ascii=False) + ';\n'
text += 'export const languageParents: Record<string, string> = ' + json.dumps(variants, ensure_ascii=False) + ';\n'
target.write_text(text, encoding='utf-8')
manifest = {'androidCommit': EXPECTED, 'source': relative, 'sha256': hashlib.sha256(raw).hexdigest(), 'languageCount': len(codes), 'variantCount': len(variants), 'output': target.relative_to(ROOT).as_posix()}
out = ROOT / 'clients/wikipedia-android/provenance/language-import.json'; out.parent.mkdir(parents=True, exist_ok=True)
out.write_text(json.dumps(manifest, indent=2) + '\n', encoding='utf-8')
print(json.dumps(manifest))
