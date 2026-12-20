"""Convert the exact upstream onboarding vectors without changing their geometry."""
from pathlib import Path
import hashlib,json,shutil,subprocess,xml.etree.ElementTree as ET
ROOT=Path(__file__).resolve().parents[2]
source=ROOT/'_sources/wikipedia-baseline-50566'
commit='6a085362ecf74ff69a3abf689038ba2882976c07'
assert subprocess.check_output(['git','-C',str(source),'rev-parse','HEAD'],text=True).strip()==commit
target=ROOT/'clients/wikipedia-android/harmony/entry/src/main/resources/base/media';target.mkdir(parents=True,exist_ok=True)
records=[];android='{http://schemas.android.com/apk/res/android}'
for index,name in enumerate(['w_nav_mark','ic_illustration_empty_feed','ic_illustration_reading_list_offline_white','ic_illustration_onboarding_analytics_white']):
    relative='app/src/main/res/'+('drawable-xxhdpi/'+name+'.png' if index==0 else 'drawable/'+name+'.xml')
    original=source/relative;output=target/('onboarding_'+str(index)+('.png' if index==0 else '.svg'))
    if index==0:shutil.copyfile(original,output)
    else:
        vector=ET.parse(original).getroot();svg=ET.Element('svg',xmlns='http://www.w3.org/2000/svg',viewBox='0 0 '+vector.get(android+'viewportWidth')+' '+vector.get(android+'viewportHeight'))
        for node in vector:
            assert node.tag=='path'
            fields={k.removeprefix(android):v for k,v in node.attrib.items()}
            assert set(fields)<=set(['pathData','fillColor','fillAlpha','strokeAlpha','fillType']),fields.keys()
            color=fields.get('fillColor','#000000');assert color.startswith('#') and len(color) in [4,7,9]
            if len(color)==4:color='#'+''.join(c*2 for c in color[1:])
            alpha=float(fields.get('fillAlpha','1'))
            if len(color)==9:alpha*=int(color[1:3],16)/255;color='#'+color[3:]
            path=ET.SubElement(svg,'path',d=fields['pathData'],fill=color)
            if alpha!=1:path.set('fill-opacity',str(alpha))
            if fields.get('fillType')=='evenOdd':path.set('fill-rule','evenodd')
        ET.ElementTree(svg).write(output,encoding='utf-8',xml_declaration=True)
    records.append({'source':relative,'sourceSha256':hashlib.sha256(original.read_bytes()).hexdigest(),'output':output.relative_to(ROOT).as_posix(),'outputSha256':hashlib.sha256(output.read_bytes()).hexdigest()})
(ROOT/'clients/wikipedia-android/provenance/onboarding-assets.json').write_text(json.dumps({'androidCommit':commit,'license':'Apache-2.0','conversion':'PNG copied byte-for-byte; vector paths, fills and opacity preserved as SVG','assets':records},indent=2)+'\n',encoding='utf8')
print('Imported '+str(len(records))+' pinned onboarding illustrations')
