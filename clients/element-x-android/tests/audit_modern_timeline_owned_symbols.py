"""Verify all owned timeline cleanup functions exist in each actual SDK ELF."""
from pathlib import Path
import argparse,json
from elf_runtime_image import defined_symbols,digest
p=argparse.ArgumentParser();p.add_argument('--schema',type=Path,required=True);p.add_argument('--build-report',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
schema=json.loads(a.schema.read_text())['types'];sdk=json.loads(a.build_report.read_text());library=Path(sdk['artifact']['path']);assert digest(library)==sdk['artifact']['sha256']
wanted={row['freeSymbol'] for row in schema.values() if row['kind']=='owned_object'};found=defined_symbols(library,wanted);report={'passed':wanted==found,'kind':'actual-sdk-timeline-owned-symbols','sdkVersion':sdk['mavenSdk'].rsplit(':',1)[-1],'sdkSha256':sdk['artifact']['sha256'],'requiredOwnedCleanupSymbols':sorted(wanted),'missingSymbols':sorted(wanted-found),'devicePass':False,'completeTaskPass':False,'agentResult':False}
(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report));raise SystemExit(0 if report['passed'] else 1)
