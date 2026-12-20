"""Prepare an isolated real-client audio regression and a synthetic silent AAC."""
from pathlib import Path
from fractions import Fraction
import argparse, hashlib, json, shutil
import av

ROOT = Path(__file__).resolve().parents[3]
p = argparse.ArgumentParser()
p.add_argument('--project',type=Path,required=True)
p.add_argument('--fixture',type=Path,required=True)
a = p.parse_args()
src=ROOT/'clients/signal-android/harmony';dst=a.project.resolve();fixture=a.fixture.resolve()
assert dst.is_relative_to(ROOT/'work') and not dst.exists()
assert fixture.is_relative_to(ROOT/'audits') and not fixture.exists()
shutil.copytree(src,dst,ignore=shutil.ignore_patterns('build','.hvigor','.benchmark-build-receipt.json'))
profile=dst/'entry/src/main/ets/platform/RegistrationProfile.ets'
before=hashlib.sha256(profile.read_bytes()).hexdigest()
text=profile.read_text(encoding='utf8')
old="CONTROLLED_REGISTRATION_ORIGIN: string = '';"
assert text.count(old)==1
profile.write_text(text.replace(old,"CONTROLLED_REGISTRATION_ORIGIN: string = 'http://127.0.0.1:18783';"),encoding='utf8')
binding={'agentResult':False,'androidVersion':'7.40.2',
         'mockBoundary':'registration/key distribution/ciphertext and attachment transport only',
         'origin':'http://127.0.0.1:18783',
         'changed':[{'path':str(profile.relative_to(dst)),'before':before,'after':hashlib.sha256(profile.read_bytes()).hexdigest()}]}
with av.open(str(fixture),'w') as container:
    stream=container.add_stream('aac',rate=48000)
    stream.layout='mono';stream.bit_rate=48000
    for i in range(1125):
        frame=av.AudioFrame(format='s16',layout='mono',samples=1024)
        frame.planes[0].update(bytes(frame.planes[0].buffer_size))
        frame.sample_rate=48000;frame.time_base=Fraction(1,48000);frame.pts=i*1024
        for packet in stream.encode(frame):container.mux(packet)
    for packet in stream.encode():container.mux(packet)
binding['fixture']={'path':str(fixture.relative_to(ROOT)),'sha256':hashlib.sha256(fixture.read_bytes()).hexdigest(),
                    'kind':'24-second synthetic silence, mono AAC, 48kHz','bytes':fixture.stat().st_size}
(dst/'integration-source-binding.json').write_text(json.dumps(binding,indent=2),encoding='utf8')
print(dst)
print(json.dumps(binding['fixture']))
