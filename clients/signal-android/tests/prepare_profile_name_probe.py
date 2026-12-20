"""Prepare only: actual OS ICU name module, public inputs, no approximation."""
from pathlib import Path
import argparse,hashlib,json,re,shutil
ROOT=Path(__file__).resolve().parents[3]
def digest(path):
    with path.open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()
def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--project',type=Path,required=True)
    parser.add_argument('--evidence',type=Path,required=True)
    parser.add_argument('--android-reference-build',type=Path,required=True)
    args=parser.parse_args();project=args.project.resolve();out=args.evidence.resolve()
    assert project.is_relative_to(ROOT/'work') and not project.exists()
    assert out.is_relative_to(ROOT/'audits') and not out.exists()
    reference=args.android_reference_build.resolve();assert reference.is_relative_to(ROOT/'audits')
    original=json.loads((reference/'report.json').read_text(encoding='utf8'))
    assert original['passed'] and original['originalSourceFilesUnmodified'] and original['nameInputCount']==49
    assert digest(Path(original['artifact']['path']))==original['artifact']['sha256']
    inputs=json.loads((reference/'assets/incoming.json').read_text(encoding='utf8'))['nameInputs'];assert len(inputs)==49
    native=ROOT/'audits/native_dependency_migration_20261210/signal-profile-name-native-build-20261217-v1'
    built=json.loads((native/'report.json').read_text(encoding='utf8'))
    assert built['passed'] and not built['deviceExecuted']
    source=ROOT/'clients/signal-android/harmony'
    assert digest(source/'entry/src/main/cpp/profile_name_icu.c')==built['sourceSha256']
    shutil.copytree(source,project,ignore=shutil.ignore_patterns('src','libs','build','.hvigor','.git','oh_modules',
      '.benchmark-build-receipt.json','native-source-binding.json'))
    out.mkdir(parents=True);shutil.copy2(__file__,out/'executed-prepare.py')
    main=project/'entry/src/main';main.mkdir(parents=True)
    shutil.copytree(source/'entry/src/main/resources',main/'resources')
    module=json.loads((source/'entry/src/main/module.json5').read_text(encoding='utf8'))
    module['module']['requestPermissions']=[]
    (main/'module.json5').write_text(json.dumps(module,indent=2),encoding='utf8')
    pages=main/'ets/pages';pages.mkdir(parents=True)
    template=Path(__file__).with_name('profile_name_probe.ets.template');shutil.copy2(template,pages/'Index.ets')
    entry=main/'ets/entryability';entry.mkdir()
    (entry/'EntryAbility.ets').write_text("import UIAbility from '@ohos.app.ability.UIAbility';\nimport window from '@ohos.window';\nexport default class EntryAbility extends UIAbility {onWindowStageCreate(stage:window.WindowStage):void{stage.loadContent('pages/Index');}}\n",encoding='utf8')
    raw=main/'resources/rawfile';raw.mkdir(exist_ok=True)
    (raw/'profile-name-inputs.json').write_text(json.dumps([{'given':r[0],'family':r[1]} for r in inputs]),encoding='utf8')
    app=project/'AppScope/app.json5';text=app.read_text(encoding='utf8')
    text,count=re.subn(r'("bundleName"\s*:\s*")[^"]+',lambda m:m[1]+'org.signal.harmony.integration.profilename.v01030',text,count=1)
    assert count==1;app.write_text(text,encoding='utf8')
    types=main/'cpp/types/profilename';types.mkdir(parents=True)
    (types/'oh-package.json5').write_text(json.dumps({'name':'libsignal_profile_name.so','version':'1.0.0','types':'./index.d.ts'}),encoding='utf8')
    (types/'index.d.ts').write_text('export interface NormalizedProfileName {givenName:string;familyName:string;joinedName:string;serializedName:string;isCJKV:boolean;icuVersion:string;}\nexport const fromParts:(given:string,family:string)=>NormalizedProfileName;\nexport interface ProfileNameNativeApi {fromParts(given:string,family:string):NormalizedProfileName;}\ndeclare const api:ProfileNameNativeApi;\nexport default api;\n',encoding='utf8')
    package=project/'entry/oh-package.json5';value=json.loads(package.read_text(encoding='utf8'))
    value['dependencies']={'libsignal_profile_name.so':'file:./src/main/cpp/types/profilename'}
    package.write_text(json.dumps(value,indent=2),encoding='utf8')
    for artifact in built['artifacts']:
        path=Path(artifact['path']);assert digest(path)==artifact['sha256']
        destination=project/'entry/libs'/artifact['abi'];destination.mkdir(parents=True)
        shutil.copy2(path,destination/path.name)
    assert {r['abi'] for r in built['artifacts']}=={'x86_64','arm64-v8a'}
    config=project/'hvigor/hvigor-config.json5';value=json.loads(config.read_text(encoding='utf8'))
    value['nodeOptions']={'maxOldSpaceSize':768,'maxSemiSpaceSize':16};value['execution']={'parallel':False,'daemon':False}
    config.write_text(json.dumps(value,indent=2),encoding='utf8')
    report=dict(prepared=True,hapBuilt=False,deviceExecuted=False,agentResult=False,fullProfileUiPassed=False,
                publicInputsOnly=True,androidDifferentialPassed=False,inputCount=len(inputs),
                nativeSourceSha256=built['sourceSha256'],nativeBuildReportSha256=digest(native/'report.json'),
                androidReferenceBuildSha256=digest(reference/'report.json'),templateSha256=digest(template))
    (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8');print(json.dumps(report))
if __name__=='__main__':main()
