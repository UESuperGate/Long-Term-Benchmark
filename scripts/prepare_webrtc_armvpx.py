"""Generate libvpx OHOS ARM dispatch with the pinned upstream rtcd generator.

Huawei Clang 15 lacks arm_neon_sve_bridge.h. Keep C/NEON/dotprod/i8mm
implementations and disable only the optional SVE/SVE2 dispatch alternatives.
"""
import hashlib,json,re,shutil,subprocess
from pathlib import Path

def prepare(source:Path,evidence:Path):
    base=source/'third_party/libvpx';config=base/'source/config'
    artifacts=[]
    for architecture in ['arm64','arm64-highbd']:
        original=config/'linux'/architecture;target=config/'ohos'/architecture
        target.mkdir(parents=True,exist_ok=True)
        for path in original.iterdir():
            if path.is_file():shutil.copyfile(path,target/path.name)
        header=(target/'vpx_config.h').read_text()
        header=re.sub(r'(#define HAVE_SVE2? )1',r'\g<1>0',header)
        (target/'vpx_config.h').write_text(header)
        assembly=(target/'vpx_config.asm').read_text()
        assembly=re.sub(r'(\.equ HAVE_SVE2?\s*,\s*)1',r'\g<1>0',assembly)
        (target/'vpx_config.asm').write_text(assembly)
        settings={name:('yes' if value=='1' else 'no') for name,value in re.findall(r'^#define ([A-Z0-9_]+) ([01])\s*$',header,re.M)}
        assert settings['HAVE_SVE']==settings['HAVE_SVE2']=='no'
        assert settings['HAVE_NEON']=='yes'
        # Git's Perl treats CR as data; upstream configuration files use LF.
        cfg=target/'libvpx.config';cfg.write_text(''.join(name+'='+value+'\n' for name,value in sorted(settings.items()) if name not in ['ARCH_X86','ARCH_X86_64']),newline='\n')
        definitions={'vp8_rtcd':'vp8/common/rtcd_defs.pl','vp9_rtcd':'vp9/common/vp9_rtcd_defs.pl','vpx_scale_rtcd':'vpx_scale/vpx_scale_rtcd.pl','vpx_dsp_rtcd':'vpx_dsp/vpx_dsp_rtcd_defs.pl'}
        for symbol,definition in definitions.items():
            command=['C:/Program Files/Git/usr/bin/perl.exe',str(base/'source/libvpx/build/make/rtcd.pl'),'--arch=armv8','--sym='+symbol,'--require-neon','--disable-sve','--disable-sve2','--config='+str(cfg),str(base/'source/libvpx'/definition)]
            result=subprocess.run(command,check=True,capture_output=True,text=True)
            assert not re.search(r'=\s*\w+_sve2?\s*;',result.stdout)
            (target/(symbol+'.h')).write_text(result.stdout)
        dest=evidence/'libvpx-ohos'/architecture;dest.mkdir(parents=True)
        for path in target.iterdir():
            if path.is_file():
                shutil.copyfile(path,dest/path.name);artifacts.append({'path':str(path.relative_to(base)),'sha256':hashlib.sha256(path.read_bytes()).hexdigest()})
    build=base/'BUILD.gn';text=build.read_text()
    if 'ltb_ohos_disable_sve' not in text:
        text='declare_args() { ltb_ohos_disable_sve = false }\n'+text
        marker='  platform_include_dir = "source/config/$os_category/$cpu_arch_full"'
        assert marker in text
        text=text.replace(marker,'  if (ltb_ohos_disable_sve && current_cpu == "arm64") { os_category = "ohos" }\n'+marker)
        text=text.replace('if (!is_win) {\n    source_set("libvpx_intrinsics_sve")','if (!is_win && !ltb_ohos_disable_sve) {\n    source_set("libvpx_intrinsics_sve")')
        text=text.replace('if (!is_win) {\n      deps += [\n        ":libvpx_intrinsics_sve",','if (!is_win && !ltb_ohos_disable_sve) {\n      deps += [\n        ":libvpx_intrinsics_sve",')
        build.write_text(text)
    shutil.copyfile(build,evidence/'libvpx-ohos/BUILD.gn')
    shutil.copyfile(__file__,evidence/'prepare_webrtc_armvpx.py')
    return {'optionalOptimizationsDisabled':['SVE','SVE2'],'retained':['C','NEON','NEON_DOTPROD','NEON_I8MM'],'reason':'Official SDK Clang 15.0.4 does not provide arm_neon_sve_bridge.h','generated':artifacts}
