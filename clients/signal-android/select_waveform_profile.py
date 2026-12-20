"""Select only source-verified audio behavior in an isolated version workspace."""
import argparse, hashlib, json
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
PROFILES={
 '556bcda58ae65abbba75bf899a43666ba6d9d427':(7402,False),
 'd0b314d2d7197c38737c6189d1f6c294e76e247e':(8284,False),
 'd8d36376f480eb4669efe8bfee94b2c196a9f7bd':(8300,True),
}
def main():
 p=argparse.ArgumentParser(description=__doc__)
 p.add_argument('--project',type=Path,required=True)
 p.add_argument('--android-commit',choices=PROFILES,required=True)
 a=p.parse_args();project=a.project.resolve()
 if not project.is_relative_to(ROOT):p.error('Project must belong to this checkout')
 profile=project/'entry/src/main/ets/platform/WaveformProfile.ets'
 original=profile.read_bytes()
 version,portable=PROFILES[a.android_commit]
 profile.write_text('// Source-bound waveform behavior. Other client capabilities are separately versioned.\n'
                    +'export const PORTABLE_WAVEFORMS_ENABLED: boolean = '+str(portable).lower()+';\n'
                    +'export const WAVEFORM_GENERATOR_VERSION: number = '+str(version)+';\n',encoding='utf8')
 record={'scope':'waveform_component_only','androidCommit':a.android_commit,'generatorVersion':version,
         'portableAudio':portable,'changedFile':profile.relative_to(project).as_posix(),
         'previousSha256':hashlib.sha256(original).hexdigest(),'sha256':hashlib.sha256(profile.read_bytes()).hexdigest(),
         'fullApplicationVersionBound':False,'taskBindingsChanged':False,'agentResult':False}
 (project/'waveform-profile-binding.json').write_text(json.dumps(record,indent=2)+'\n',encoding='utf8')
 print(json.dumps(record))
if __name__=='__main__':main()
