"""Freeze a JPEG-only extension of the passed render fixture, without a build."""
import argparse
import ast
import hashlib
import json
from pathlib import Path
import shutil

ROOT=Path(__file__).resolve().parents[3]
AUDITS=ROOT/'audits/wikipedia_full_migration_20261210'


def read(path):return json.loads(path.read_text(encoding='utf8'))
def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser=argparse.ArgumentParser();parser.add_argument('--evidence',type=Path,required=True);args=parser.parse_args()
    out=args.evidence.resolve();assert out.is_relative_to(AUDITS);out.mkdir(exist_ok=False)
    prior=AUDITS/'article-agent-render-http-core-preflight-20261217-v1'
    default=AUDITS/'article-agent-render-http-core-preflight-20261217-v2'
    jpeg=AUDITS/'article-agent-jpeg-http-core-preflight-20261217-v1'
    for directory in [prior,default,jpeg]:
        report=read(directory/'report.json');assert report['passed'] and report['ownedServiceProcessAbsent'] and report['ownedServiceListenerAbsenceVerified']
    old_graph=read(prior/'actual-core-graph.json');default_graph=read(default/'actual-core-graph.json');jpeg_graph=read(jpeg/'actual-core-graph.json')
    assert old_graph['document']==default_graph['document'],'The existing default article fixture changed'
    def records(graph):return {row['url']:row['record']['key'] for row in graph['resources']}
    old_records=records(old_graph);default_records=records(default_graph);new_records=records(jpeg_graph)
    assert old_records==default_records and len(default_records)==43 and len(new_records)==44
    assert all(new_records[url]==value for url,value in default_records.items())
    extra=set(new_records)-set(default_records);assert len(extra)==1
    extra_url=extra.pop();assert extra_url.endswith('/article-agent-fixture.jpg')
    assert new_records[extra_url]=='e6bed21fa9337a80b5aadceb0ece7098cc46cdee34b11e80e80c4029d258ec7e'
    native=read(AUDITS/'article-agent-render-native-20261217-v1/report.json');assert native['passed'] and native['absenceVerified']
    artifact_dir=AUDITS/'article-agent-product-build-20261217-v5/frozen';freeze=read(artifact_dir/'freeze.json');assert freeze['passed']
    assert sha(artifact_dir/'subject.hap')==freeze['hapSha256']==native['hapSha256']
    project=Path(freeze['project']);source_freeze=read(project/'source-freeze.json')
    for name,digest in source_freeze['allInputSha256'].items():assert sha(project/name)==digest,name
    sources=[]
    for name in ['harmony_article_agent_graph.py','article_agent_graph_service.py','article_agent_graph_http_core.cjs','check_article_agent_graph_service.py']:
        source=Path(__file__).with_name(name)
        if source.suffix=='.py':ast.parse(source.read_text(encoding='utf8'))
        shutil.copy2(source,out/name);sources.append({'path':source.relative_to(ROOT).as_posix(),'sha256':sha(source)})
    report={'passed':True,'preparationOnly':True,'applicationInstalled':False,'hapRebuilt':False,'nativeJpegRenderingPassed':False,
            'nativeClientPassed':False,'canonicalCaseVerdict':False,'historicalAcceptanceChanged':False,
            'priorPngCssMathNativePassed':True,'priorDefaultDocumentUnchanged':True,'prior43ResourceHashesUnchanged':True,
            'newResourceCount':44,'newInitialRoots':4,'jpegSource':'android-image-share-v3/shared-image.jpg',
            'jpegSha256':new_records[extra_url],'jpegBytes':344575,'expectedJpegDimensions':[1280,1657],
            'sameFrozenHapSha256':freeze['hapSha256'],'project':freeze['project'],'bundle':freeze['bundle'],
            'sources':sources,'pending':['Actual native JPEG complete/natural dimensions/nonzero layout','Actual JPEG ArrayBuffer/byteLength','Complete 44-resource HOME/cold503/Find/cleanup round'],
            'nativeCommandOptions':['--render-probe','--jpeg-render-probe']}
    shutil.copy2(__file__,out/Path(__file__).name);(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps({key:report[key] for key in ['passed','preparationOnly','priorDefaultDocumentUnchanged','newResourceCount','nativeJpegRenderingPassed']}))


if __name__=='__main__':main()
