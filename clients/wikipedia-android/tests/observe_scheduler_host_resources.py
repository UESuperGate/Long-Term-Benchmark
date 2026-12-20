"""Passive host context alongside one real scheduler round; never touches devices."""
import argparse
import json
import time
from pathlib import Path
import psutil

parser=argparse.ArgumentParser();parser.add_argument('--evidence',type=Path,required=True);parser.add_argument('--max-seconds',type=int,default=2100);args=parser.parse_args()
out=args.evidence.resolve();assert out.is_dir()
started=time.monotonic();reason='durationLimit'
try:
    psutil.cpu_percent()
    with (out/'host-resource-observation.jsonl').open('x',encoding='utf8') as log:
        while time.monotonic()-started<args.max_seconds:
            if (out/'report.json').exists():reason='roundFinished';break
            memory=psutil.virtual_memory()
            log.write(json.dumps({'at':time.time(),'elapsedSec':round(time.monotonic()-started,1),
                                 'availableMiB':memory.available//1048576,'cpuPercent':psutil.cpu_percent(),
                                 'deviceOperationsStarted':False})+'\n');log.flush()
            time.sleep(5)
except KeyboardInterrupt:reason='interrupted'
finally:
    (out/'host-resource-observer-finished.json').write_text(json.dumps({'stopReason':reason,'seconds':round(time.monotonic()-started,1),'deviceOperationsStarted':False,'productClockChanged':False},indent=2),encoding='utf8')
