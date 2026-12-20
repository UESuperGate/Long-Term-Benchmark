"""Import all localized example messages from the exact Android reference."""
from pathlib import Path
import hashlib, json, re, subprocess, xml.etree.ElementTree as ET
ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / '_sources/wikipedia-baseline-50566'
COMMIT = '6a085362ecf74ff69a3abf689038ba2882976c07'
assert subprocess.check_output(['git','-C',str(SOURCE),'rev-parse','HEAD'],text=True).strip() == COMMIT
model = SOURCE / 'app/src/main/java/org/wikipedia/talk/template/TalkTemplatesViewModel.kt'
text = model.read_text(encoding='utf8')
def keys(name):
    value = re.search(r'private val '+name+r' = listOf\((.*?)\)', text, re.S).group(1)
    return re.findall(r'R.string.(\w+)',value)
subjects = keys('savedMessagesSubjectList'); bodies = keys('savedMessagesBodyList')
titles = re.findall(r'"([^"]*)"',re.search(r'private val savedMessagesTitleList = listOf\((.*?)\)',text,re.S).group(1))
assert len(subjects) == 10 and len(bodies) == len(titles) == 11
wanted = set(subjects+bodies); data = {}; files = []
for folder in sorted((SOURCE/'app/src/main/res').glob('values*')):
    qualifier = folder.name[7:] if folder.name != 'values' else 'en'
    if not re.fullmatch(r'[a-z]{2,3}(?:-r[A-Z]{2})?|b\+[\w+]+',qualifier): continue
    locale = qualifier[2:].replace('+','-').lower() if qualifier.startswith('b+') else qualifier.replace('-r','-').lower()
    values = {}
    for path in sorted(folder.glob('*.xml')):
        xml = ET.fromstring(path.read_bytes()); found = False
        for node in xml.findall('string'):
            if node.attrib.get('name') not in wanted: continue
            value = ''.join(node.itertext())
            value = re.sub(r'\\u([0-9a-fA-F]{4})',lambda m:chr(int(m[1],16)),value)
            value = re.sub(r'\\([ntr\'"\\@?])',lambda m:{'n':'\n','t':'\t','r':'\r'}.get(m[1],m[1]),value)
            values[node.attrib['name']] = value; found = True
        if found: files.append({'path':path.relative_to(SOURCE).as_posix(),'sha256':hashlib.sha256(path.read_bytes()).hexdigest()})
    if values: data[locale] = values
assert wanted <= data['en'].keys()
target = ROOT/'clients/wikipedia-android/harmony/entry/src/main/ets/core/TalkTemplateData.ts'
output = '// Generated from Wikipedia Android '+COMMIT+'; Apache-2.0.\n'
output += 'export const talkTemplateSubjects: string[] = '+json.dumps(subjects)+';\n'
output += 'export const talkTemplateBodies: string[] = '+json.dumps(bodies)+';\n'
output += 'export const talkTemplateTitles: string[] = '+json.dumps(titles)+';\n'
output += 'export const talkTemplateStrings: Record<string, Record<string, string>> = '+json.dumps(data,ensure_ascii=False)+';\n'
target.write_text(output,encoding='utf8')
record={'androidCommit':COMMIT,'modelSha256':hashlib.sha256(model.read_bytes()).hexdigest(),'locales':len(data),'files':files,'outputSha256':hashlib.sha256(target.read_bytes()).hexdigest()}
(ROOT/'clients/wikipedia-android/provenance/talk-template-import.json').write_text(json.dumps(record,indent=2)+'\n')
print(json.dumps({'locales':len(data),'files':len(files),'bytes':target.stat().st_size}))
