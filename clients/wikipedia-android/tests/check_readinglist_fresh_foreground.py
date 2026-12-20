"""Regression for a historical-event race, with shell boundaries modelled."""
import argparse
import ast
import hashlib
import json
from pathlib import Path
import shutil

ROOT=Path(__file__).resolve().parents[3]


def main():
    parser=argparse.ArgumentParser();parser.add_argument('--evidence',type=Path,required=True);args=parser.parse_args()
    out=args.evidence.resolve();assert out.is_relative_to(ROOT/'audits');out.mkdir(exist_ok=False)
    source=Path(__file__).with_name('harmony_readinglist_cold_ui.py');tree=ast.parse(source.read_text(encoding='utf8'))
    main_node=next(node for node in tree.body if isinstance(node,ast.FunctionDef) and node.name=='main')
    helper=next(node for node in main_node.body if isinstance(node,ast.FunctionDef) and node.name=='fresh_foreground')
    history_path=ROOT/'audits/wikipedia_full_migration_20261210/readinglist-logout-lifecycle-native-20261217-v1/warm-ui-ability-events.json'
    history=json.loads(history_path.read_text(encoding='utf8'));previous=history[-1]['pid'];older=history[0]['pid']
    assert previous!=older and next(row for row in reversed(history) if row['pid']!=previous)['pid']==older
    bundle='org.wikipedia.harmony.integration.publichostmodel';trace=[];current=list(history);correct=True;absent=True
    def command(*parts):trace.append(parts);return bundle if correct else 'other.public.bundle'
    namespace={'events':lambda name:current,'command':command,'pid_absent':lambda pid:absent,'bundle':bundle}
    exec(compile(ast.Module(body=[helper],type_ignores=[]),str(source),'exec'),namespace);picker=namespace['fresh_foreground']
    assert picker(previous,history) is None and trace==[]
    fresh={'event':'foreground','pid':previous+1000,'at':history[-1]['at']+1000};current=[*history,fresh]
    assert picker(previous,history)==fresh
    correct=False;assert picker(previous,history) is None
    correct=True;absent=False;assert picker(previous,history) is None
    absent=True;current=[*history,{**fresh,'at':history[-1]['at']-1}];assert picker(previous,history) is None
    report={'passed':True,'hostOnly':True,'nativeClientPassed':False,'applicationInstalled':False,'modelledShellAndNewEvent':True,
            'actualHistoricalEventsReproducedOldRace':True,'oldSelectorWouldPickHistoricalPid':older,'currentOldPid':previous,
            'historicalEventRejected':True,'newerUnseenLiveBundleAccepted':True,'wrongBundleRejected':True,'oldLiveProcessRejected':True,'olderTimestampRejected':True,
            'sourceSha256':hashlib.sha256(source.read_bytes()).hexdigest(),'productionCodeModified':False,'canonicalCaseVerdict':False}
    shutil.copy2(source,out/source.name);shutil.copy2(__file__,out/Path(__file__).name);shutil.copy2(history_path,out/'actual-failed-round-history.json')
    (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8');print(json.dumps({'passed':True,'oldHistoricalPid':older,'tests':5,'nativeClientPassed':False}))


if __name__=='__main__':main()
