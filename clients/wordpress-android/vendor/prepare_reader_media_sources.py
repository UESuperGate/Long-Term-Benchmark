"""Archive complete pinned Reader media dependencies and unchanged methods.

Source preparation only. No compiler, SDK, device or canonical generated-module
replacement. Full renderer methods are preserved for the next production stage.
"""
import argparse,hashlib,json,shutil
from pathlib import Path

ROOT=Path(__file__).resolve().parents[3]
parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--evidence',type=Path,required=True);args=parser.parse_args()
out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
(out/'prepare-source.py').write_bytes(Path(__file__).read_bytes())
destination=ROOT/'clients/wordpress-android/vendor/reader-media'
assert not destination.exists(),'Preserve existing prepared sources rather than overwriting them'
destination.mkdir()
records=[]
def copy(source,target):
    data=source.read_bytes();target=destination/target;target.parent.mkdir(parents=True,exist_ok=True);target.write_bytes(data)
    records.append({'source':str(source),'path':str(target.relative_to(destination)),'sha256':hashlib.sha256(data).hexdigest(),'bytes':len(data),'unchanged':True})
def method(data,name):
    import re
    match=list(re.finditer(rb'(?m)^    (?:public|private) (?:static )?[^\r\n;{}=]+\b'+name.encode()+rb'\(',data))
    assert len(match)==1,(name,len(match));start=match[0].start();position=data.index(b'{',match[0].end());depth=0;state='normal'
    while position<len(data):
        value=data[position];following=data[position:position+2]
        if state in ('string','char'):
            if value==92:position+=2;continue
            if value==(34 if state=='string' else 39):state='normal'
        elif state=='line':
            if value==10:state='normal'
        elif state=='comment':
            if following==b'*/':state='normal';position+=2;continue
        elif following==b'//':state='line';position+=2;continue
        elif following==b'/*':state='comment';position+=2;continue
        elif value in (34,39):state='string' if value==34 else 'char'
        elif value==123:depth+=1
        elif value==125:
            depth-=1
            if depth==0:return data[start:position+1]
        position+=1
    raise AssertionError('Unclosed original method '+name)

try:
    reader=ROOT/'_sources/wordpress-baseline-237/WordPress/src/main/java/org/wordpress/android'
    base=ROOT/'_sources/wordpress-baseline-236-complete/WordPress/src/main/java/org/wordpress/android'
    paths=['ui/reader/ReaderPostRenderer.java','ui/reader/ReaderResourceVars.java','ui/reader/utils/ReaderImageScanner.java',
           'ui/reader/utils/ReaderIframeScanner.java','ui/reader/utils/ReaderEmbedScanner.java','ui/reader/utils/ReaderHtmlUtils.java',
           'ui/reader/utils/ImageSizeMap.java','ui/reader/models/ReaderImageList.java','ui/reader/utils/SrcsetImage.kt',
           'ui/reader/utils/ReaderUtils.java','models/ReaderPostDiscoverData.java']
    for relative in paths:
        assert (reader/relative).read_bytes()==(base/relative).read_bytes(),'Preserve version differences before sharing '+relative
        copy(reader/relative,'wordpress/'+relative)
    for relative in ('android/net/Uri.java','android/net/UriCodec.java'):
        copy(ROOT/'_sources/wordpress-parallel-android-uri37-20261217-v1'/relative,'android37/'+relative)
    for source in sorted((ROOT/'_sources/wordpress-parallel-android-json37-20261217-v1/org/json').glob('*.java')):
        copy(source,'android37/org/json/'+source.name)
    assert len(list((destination/'android37/org/json').glob('*.java')))==6
    compiled=ROOT/'_sources/wordpress-cloud-fixture-237-20261216/WordPress/build/tmp/kotlin-classes/jetpackWasabiDebug/org/wordpress/android/ui/reader/utils/SrcsetImage.class'
    copy(compiled,'original-bytecode/org/wordpress/android/ui/reader/utils/SrcsetImage.class')
    renderer=(reader/'ui/reader/ReaderPostRenderer.java').read_bytes();methods=[]
    for name in ('hasTiledGallery','resizeImages','resizeIframes','injectJSForSpecificEmbedSupport','replaceImageTag','makeImageTag','makeFullSizeImageTag','getPostContent','removeInlineStyles','replaceIframeTag','getImageSize','getImageSizeFromAttachments','getImageSizeFromQueryParams','getImageOriginalSizeFromAttributes','getImageSizeFromAttributes','pxToDp'):
        data=method(renderer,name);target=destination/'original-methods'/(name+'.java.txt');target.parent.mkdir(exist_ok=True);target.write_bytes(data)
        methods.append({'name':name,'sha256':hashlib.sha256(data).hexdigest(),'bytes':len(data),'unchangedRawBytes':True})
    boundary={'prepared':True,'compiled':False,'nativePassed':False,'canonicalChanged':False,'originalSourcePairsIdentical':True,'originalFiles':records,'originalRendererMethods':methods,
              'sourceVersion':'WordPress23.6/23.7 common methods, Android37 SDK-sources22046174d8b2f2e77a5543cc1aebe906634adb3f',
              'binaryBoundary':'Only unchanged common SrcsetImage Kotlin data tuple reused from prior Wasabi compilation; no flavor/Vanilla UI role inference.',
              'remaining':['Complete source-driven media wrapper/platform input binding and compiler','JVM plus actual Android URL/regex/float/image-size differential','Production worker/resource sizing and native gallery/embed/navigation UI'],
              'policy':'No regex URI substitute, cropped method, simplified Photon/attachment/srcset rules, fake media request or wholeReader promotion.'}
    (destination/'source-boundary.json').write_text(json.dumps(boundary,indent=2)+'\n',encoding='utf8')
    (out/'report.json').write_text(json.dumps(boundary,indent=2)+'\n',encoding='utf8')
    print(json.dumps({'prepared':True,'originalFiles':len(records),'rendererMethods':len(methods),'compiled':False}))
except BaseException as error:
    (out/'failure.json').write_text(json.dumps({'error':str(error),'partialSourcesPreserved':True},indent=2)+'\n',encoding='utf8');raise
