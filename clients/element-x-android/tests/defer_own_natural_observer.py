"""Pause/resume only our observer while it owns no UI lock; device keeps running."""
from pathlib import Path
import argparse,hashlib,json,psutil,sys,time
ROOT=Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,LOCK_NB,LOCK_UN,flock,lock_path
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);p.add_argument('--serial',default='127.0.0.1:15555');p.add_argument('--minimum-mib',type=int,default=2048);p.add_argument('--resume',action='store_true');p.add_argument('--wait-resume',action='store_true');a=p.parse_args();out=a.evidence.resolve();state=out/'observer-memory-defer.json';available=psutil.virtual_memory().available//1048576
if a.wait_resume:
 while available<a.minimum_mib:
  print(json.dumps({'phase':'waiting-memory-to-resume-own-observer','availableMiB':available,'requiredMiB':a.minimum_mib}),flush=True);time.sleep(10);available=psutil.virtual_memory().available//1048576
if a.resume or a.wait_resume:
 row=json.loads(state.read_text());assert row['suspended'];process=psutil.Process(row['pid']);assert process.create_time()==row['created'];assert available>=a.minimum_mib
 process.resume();row.update(suspended=False,resumedAvailableMiB=available);state.write_text(json.dumps(row,indent=2)+'\n');print(json.dumps(row));raise SystemExit(0)
assert available<a.minimum_mib,'No need to defer'
progress=json.loads((out/'progress.json').read_text());assert progress['phase']=='desktop-natural-background-wait' and progress['deviceLockHeld'] is False
matches=[]
for process in psutil.process_iter(['name','cmdline']):
 args=process.info['cmdline'] or []
 if not args or not any(Path(value).name=='modern_product_link_device.py' for value in args):continue
 if '--evidence' in args and Path(args[args.index('--evidence')+1]).resolve()==out:matches.append(process)
assert len(matches)==1;process=matches[0];assert not process.children()
with lock_path('ltb-arkts-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
 flock(lock,LOCK_EX|LOCK_NB)
 try:
  process.suspend()
  try:
   assert process.is_running() and not process.children()
   row={'suspended':True,'pid':process.pid,'created':process.create_time(),'availableMiB':available,'minimumMiB':a.minimum_mib,'deviceApplicationPaused':False,'serviceTtlExtended':False,'reason':'observer-only UI resource gate after natural background duration'}
   state.write_text(json.dumps(row,indent=2)+'\n');print(json.dumps(row))
  except BaseException:process.resume();raise
 finally:flock(lock,LOCK_UN)
